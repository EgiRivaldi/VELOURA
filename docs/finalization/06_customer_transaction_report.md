# VELOURA Finalization - Phase 4: Real Customer Transaction, Cart, Wishlist, Checkout & Stock Reservation Report

- **Tanggal:** 2026-12-09
- **Workspace:** `C:\xampp\htdocs\VELOURA`
- **Branch:** `phase-4-customer-transaction` (bercabang dari checkpoint Phase 3 `2420b11`)
- **Stack Terverifikasi:** Laravel 13.46.0, PHP 8.4.28, Composer 2.11.3, MariaDB 10.4.32 (`127.0.0.1:3306`), Flutter Web & Dart SDK `^3.13.3`
- **Status Keseluruhan Phase 4:** `PARTIAL` (Migrasi MariaDB, REST API transaksi, reservasi stok atomik, idempotency, real two-connection concurrency test, Laravel Test 54/54, Composer Audit 0 CVE, dan Flutter Analyze `PASS`; `flutter test` pada terminal Agent `BLOCKED` oleh proxy loopback HTTP 403 dan pengujian End-to-End browser oleh pengguna belum dieksekusi).

---

## 1. Kondisi Sebelum dan Sesudah Phase 4

| Aspek | Sebelum Phase 4 | Sesudah Phase 4 |
|---|---|---|
| Wishlist Customer | In-memory `WishlistNotifier` (hilang saat refresh) | `ApiWishlistRepository` -> MariaDB tabel `wishlists` (unik per `(id_user, id_product)`) |
| Keranjang Belanja | `MockCartRepository` di memori, tanpa `id_variant` | `ApiCartRepository` -> MariaDB tabel `carts` berelasi `id_variant`, tidak mengurangi/mereservasi stok |
| Perhitungan Harga | Di-hitung lokal Flutter + biaya admin QRIS dummy `Rp 750` | Dihitung murni di server (`POST /api/v1/checkout/preview` & `POST /api/v1/checkout`), `admin_fee = 0` |
| Checkout & Invoice | `MockOrderRepository`, invoice lokal `TWL-...`, tanpa idempotency | Transaksional atomik di MariaDB, invoice `VLR-YYYYMMDD-NNNNNN` bebas race condition, `X-Idempotency-Key` |
| Reservasi Stok | In-memory lokal Flutter | `DB::transaction()` + `lockForUpdate()` urutan `id_variant ASC`, `reserved_stock` bertambah, `physical stock` tetap |
| Pembatalan & Kedaluwarsa | In-memory lokal | `POST /api/v1/orders/{id}/cancel` (idempotent) & command `php artisan veloura:expire-orders` melepas `reserved_stock` tepat 1 kali |
| Pembayaran QRIS | QRIS placeholder palsu, NMID dummy, upload bukti simulasi, tombol verifikasi palsu | Dinonaktifkan di mode operasional; tampil status jujur integrasi Phase 5 |
| Visibilitas Pesanan Admin / Super Admin | Terisolasi kosong / mock | `GET /api/v1/admin/orders` baca-saja nyata; pesanan `unpaid` tidak pernah dihitung sebagai pendapatan |

---

## 2. Mock Repository yang Diganti

- **`MockCartRepository`** (`lib/data/repositories/cart_repository.dart`): diganti di mode operasional oleh **`ApiCartRepository`** (`lib/data/repositories/api_cart_repository.dart`); dipertahankan dengan `@visibleForTesting` khusus automated tests.
- **`MockOrderRepository`** (`lib/data/repositories/order_repository.dart`): diganti di mode operasional oleh **`ApiOrderRepository`** (`lib/data/repositories/api_order_repository.dart`); dipertahankan dengan `@visibleForTesting` khusus automated tests.
- **In-memory Wishlist**: diganti di mode operasional oleh **`ApiWishlistRepository`** (`lib/data/repositories/wishlist_repository.dart`).
- **`MockPaymentRepository`** (`lib/data/repositories/payment_repository.dart`): ditandai `@visibleForTesting`, biaya admin QRIS dummy `750` diubah menjadi `0`, dan alur pembayaran simulasi dinonaktifkan dari mode operasional.

---

## 3. Struktur Database Aktual

### Backup Sebelum Perubahan
- File backup terverifikasi: `database/backup_db_twinslady_dev_pre_phase4.sql` (`67.014 bytes`, `-- Dump completed on 2026-12-09 12:23:22`, gitignored).

### Ringkasan Tabel Transaksi (`db_twinslady_dev`)
- `wishlists` *(baru)*: `id_wishlist`, `id_user` (FK `users`), `id_product` (FK `products`), `created_at`, unique `uk_wishlist_user_product(id_user, id_product)`.
- `invoice_sequences` *(baru)*: `sequence_date` (PK), `last_number`, `updated_at` untuk urutan nomor invoice `VLR-YYYYMMDD-NNNNNN` bebas race condition.
- `carts`: menggunakan tabel existing tanpa duplikasi, ditambah `unit_price_snapshot`, `updated_at`, dan unique `uk_carts_user_variant(id_user, id_variant)`.
- `orders`: ditambah `discount_total`, `payment_status`, `reservation_status`, `reservation_expires_at`, `cancelled_at`, `expired_at`, `idempotency_key`, `idempotency_fingerprint`, dan unique `uk_orders_user_idempotency(id_user, idempotency_key)`.
- `order_items`: ditambah snapshot permanen `product_name_snapshot`, `product_image_snapshot`, `variant_sku_snapshot`, `original_price_snapshot`, `line_total`.
- `payments`: ditambah kolom kesiapan Midtrans Core API QRIS (`gateway_provider`, `gateway_environment`, `external_order_id`, `external_transaction_id`, `payment_type`, `currency`, `attempt_number`, `is_active_attempt`, `settled_at`, `gateway_event_ref`, `created_at`, `updated_at`).
- `payment_methods`: penyesuaian non-destruktif (`QRIS` aktif dengan `admin_fee = 0`; `DANA E-Wallet` & `BCA Virtual Account` diset `is_active = 0` tanpa menghapus data historis).
- Seluruh 9 produk aktif existing (termasuk produk hasil uji manual Phase 3) tetap utuh tanpa diubah statusnya.

---

## 4. Migration yang Ditambahkan

- `backend/database/migrations/2026_12_09_000005_add_phase4_transaction_wishlist_and_midtrans_readiness.php` (non-destruktif, menggunakan `Schema::hasTable`, `Schema::hasColumn`, dan pemeriksaan `SHOW INDEX`).
- Status migrasi: **20/20 migrasi `[Ran]`** pada `db_twinslady_dev` dan `db_veloura_test`.

---

## 5. Implementasi Wishlist

- Endpoint: `GET /api/v1/wishlist`, `POST /api/v1/wishlist`, `DELETE /api/v1/wishlist/{productId}` (`WishlistController`).
- Dilindungi `['auth:sanctum', 'active', 'role:customer']` dan isolasi kepemilikan `id_user`.
- `Wishlist::firstOrCreate` + unique constraint `(id_user, id_product)` mencegah duplikasi.
- Produk yang dinonaktifkan tetap ditampilkan secara jujur (`is_available: false`) tanpa merusak data historis.
- Ikon favorit pada `ProductCardItem` dan `WishlistScreen` tersinkronisasi dengan `wishlistProvider` dan otomatis dikosongkan saat logout/berganti akun.

---

## 6. Implementasi Keranjang

- Endpoint: `GET /api/v1/cart`, `POST /api/v1/cart/items`, `PATCH /api/v1/cart/items/{id}`, `DELETE /api/v1/cart/items/{id}`, `DELETE /api/v1/cart` (`CartController`).
- Validasi backend: produk aktif, varian aktif, quantity bilangan bulat positif, quantity tidak melebihi `available_stock`, kepemilikan akun (`403` untuk akses lintas akun).
- Menambahkan ke keranjang **tidak** mengubah `stock` maupun `reserved_stock`.
- Produk sama dengan varian berbeda tersimpan sebagai item terpisah; kombinasi `(user, variant)` sama digabungkan secara aman tanpa duplikasi baris.
- `CartScreen` mendukung pilih item untuk checkout (`Checkbox`), pull-to-refresh, empty state, dan error retry.

---

## 7. Server-Side Price Calculation

- Seluruh subtotal, diskon nyata (`original_price > price`), `admin_fee = 0`, dan `grand_total` dihitung murni oleh `OrderReservationService` di backend dalam satuan integer IDR.
- Nilai harga/subtotal/total yang dikirim klien diabaikan.
- Biaya admin QRIS dummy `Rp 750` telah dihapus (`admin_fee = 0`).
- Jika harga produk berubah setelah Customer membuka pratinjau checkout (`expected_grand_total` tidak cocok dengan total terbaru server), backend menolak dengan `HTTP 409 (price_changed)` beserta nominal terbaru agar Customer meninjau ulang.

---

## 8. Implementasi Checkout

- Endpoint: `POST /api/v1/checkout/preview` dan `POST /api/v1/checkout` (`CheckoutController`).
- Seluruh langkah (validasi ownership, validasi produk/varian aktif, agregasi quantity per varian, row locking, validasi stok tersedia, pembuatan invoice VLR, penyimpanan `orders` & `order_items` beserta snapshot, penambahan `reserved_stock`, penghapusan item keranjang terproses) dijalankan atomik dalam `DB::transaction(..., 3)`.
- Informasi toko Click & Collect bersumber dari `backend/config/veloura.php` (`VELOURA_STORE_*`); bila belum dikonfigurasi, sistem menampilkan pesan jujur bahwa konfigurasi alamat dan jam operasional toko belum diatur.

---

## 9. Checkout Idempotency

- Header `X-Idempotency-Key` wajib disertakan pada `POST /api/v1/checkout`.
- Fingerprint SHA-256 dihitung secara deterministik dari payload request (`user_id`, `cart_item_ids`, `payment_method`, `notes`, `expected_grand_total`) agar retry pasca-timeout tetap menghasilkan fingerprint identik meski keranjang sudah dikosongkan.
- Database menegakkan unique constraint `uk_orders_user_idempotency(id_user, idempotency_key)`.
- Request identik mengembalikan pesanan sebelumnya (`HTTP 200`, `idempotent_replay: true`) tanpa reservasi ganda; key sama dengan payload berbeda ditolak (`HTTP 409 idempotency_conflict`).

---

## 10. Invoice Generation

- `InvoiceNumberGenerator` menghasilkan nomor unik `VLR-YYYYMMDD-NNNNNN` menggunakan tabel `invoice_sequences` dengan `insertOrIgnore` + `lockForUpdate()` di dalam transaksi checkout.
- Tidak menggunakan `COUNT(*)`; bebas konflik saat checkout bersamaan; invoice historis berprefix `TWL-` tidak diubah.

---

## 11. Order State Machine

Status dipisahkan menjadi 3 kolom independen pada tabel `orders`:
- **`order_status`:** `menunggu_pembayaran` -> `dibayar` -> `diproses` -> `siap_diambil` -> `selesai` (alternatif: `dibatalkan`, `kedaluwarsa`).
- **`payment_status`:** `unpaid`, `pending`, `paid`, `cancelled`, `expired`.
- **`reservation_status`:** `reserved`, `released`, `committed`, `expired`.

Tidak ada endpoint operasional yang mengizinkan Customer, Admin, atau Super Admin mengubah pesanan menjadi `paid` tanpa verifikasi payment gateway.

---

## 12. Stock Reservation

- Formula konsisten: `Available Stock = Physical Stock - Reserved Stock`.
- Saat checkout: `physical stock` tetap, `reserved_stock += qty`, `available_stock` berkurang.
- Penguncian baris `product_variants` dilakukan dalam urutan `id_variant ASC` dengan `lockForUpdate()` sebelum pembaruan, mencegah deadlock dan overselling.
- Kompatibel penuh dengan `POST /api/v1/admin/variants/{id}/adjust-stock` Phase 3 (Admin ditolak dengan `422 below_reserved_stock` bila mencoba menurunkan stok fisik di bawah `reserved_stock`).
- **Temuan & perbaikan nyata dari uji konkurensi:** Uji dua koneksi independen sempat memicu deadlock InnoDB `SQLSTATE[40001]` karena gap-lock pada cek idempotency dan lock `carts` sebelum `product_variants`. Setelah urutan lock diperbaiki dan retry transaksi diaktifkan (`DB::transaction(..., 3)`), uji konkurensi lulus bersih (tepat 1 transaksi sukses, 1 ditolak `insufficient_stock`).

---

## 13. Reservation Expiration

- Durasi default: `30 menit` (`VELOURA_RESERVATION_MINUTES`, tersimpan di `orders.reservation_expires_at` berbasis waktu server).
- Command Artisan: `php artisan veloura:expire-orders` (`backend/app/Console/Commands/ExpireOrdersCommand.php`), terdaftar di scheduler `backend/routes/console.php` (`everyFiveMinutes()->withoutOverlapping()`).
- Idempotent dan aman dijalankan bersamaan: memeriksa status & waktu server di bawah `lockForUpdate()`, melepas `reserved_stock` tepat 1 kali tanpa menyentuh `physical stock`, lalu mengubah status ke `kedaluwarsa` / `expired`.
- Untuk local development, jalankan manual `php artisan veloura:expire-orders` atau `php artisan schedule:work` di PowerShell lokal (tidak ada daemon tersembunyi).

---

## 14. Order Cancellation

- Endpoint: `POST /api/v1/orders/{id}/cancel`.
- Memverifikasi kepemilikan (`403` untuk akun lain), status `menunggu_pembayaran`, dan `payment_status != paid`.
- Idempotent: membatalkan ulang pesanan yang sudah `dibatalkan` mengembalikan `200` (`already_cancelled: true`) tanpa melepas `reserved_stock` dua kali.
- Tidak menghapus `orders` atau `order_items` historis dan tidak mengubah `physical stock`.

---

## 15. Riwayat Pesanan

- Endpoint: `GET /api/v1/orders` (paginasi + filter `status`) dan `GET /api/v1/orders/{id}`.
- Hanya mengembalikan pesanan milik Customer yang sedang login.
- Snapshot pada `order_items` memastikan nama produk, varian, dan harga saat pembelian tetap konsisten walau produk kemudian diubah harganya atau dinonaktifkan.

---

## 16. Isolasi Data Pengguna

- Seluruh endpoint Customer memeriksa `$request->user()->id_user` di backend (bukan hanya di Flutter).
- Provider Flutter (`wishlistProvider`, `cartProvider`, `customerOrdersProvider`, `checkoutProvider`) memantau `currentUserProvider` sehingga otomatis mengosongkan state ketika logout atau berganti akun.
- Tidak ada data dummy pada pengguna nyata.

---

## 17. Integrasi Flutter

- Seluruh layar Customer (`ProductCardItem`, `WishlistScreen`, `CartScreen`, `CheckoutScreen`, `PaymentInstructionScreen`, `CustomerOrdersPage`, `CustomerOrderDetailScreen`) terhubung ke API nyata dengan loading, error retry, dan empty state, sembari mempertahankan tema pink-putih, font Poppins, logo VELOURA, dan layout existing.

---

## 18. Integrasi Daftar Pesanan Admin

- Endpoint read-only `GET /api/v1/admin/orders` dan `GET /api/v1/admin/orders/{id}` (`role:admin,super_admin`).
- `adminOrdersListProvider`, `adminDashboardStatsProvider`, `saDashboardStatsProvider`, dan `saPaymentsListProvider` terhubung ke pesanan nyata di MariaDB.
- Pesanan `unpaid`/`pending`/`cancelled`/`expired` **tidak** dihitung sebagai `verified_revenue` (`Rp 0` hingga pembayaran sah di Phase 5).
- `pickup_code` selalu bernilai `null` pada respons API sebelum pesanan berstatus `paid` dan `siap_diambil`/`selesai`.

---

## 19. Status Penghapusan Dummy Payment

- **PASS:** QR Code placeholder, NMID dummy, upload bukti pembayaran simulasi, tombol konfirmasi/verifikasi pembayaran palsu, dan biaya admin QRIS dummy `Rp 750` telah dihapus dari alur operasional.
- `PaymentInstructionScreen` kini menampilkan pesan jujur: *"Pesanan tersimpan. Layanan pembayaran QRIS sedang dalam tahap integrasi."*, nomor invoice `VLR-...`, status reservasi, batas waktu reservasi, dan tombol pembatalan pesanan.

---

## 20. Kesiapan Schema Pembayaran Midtrans

- **PASS:** Tabel `payments` telah memiliki kolom `gateway_provider`, `gateway_environment`, `external_order_id` (unique), `external_transaction_id` (unique), `payment_type`, `currency`, `attempt_number`, `is_active_attempt`, `settled_at`, `gateway_event_ref`.
- Kontrak `PaymentGatewayInterface` (`backend/app/Services/Transaction/PaymentGatewayInterface.php`) telah dipisahkan dari `OrderReservationService` sehingga Phase 5 dapat langsung menghubungkan Midtrans Core API QRIS tanpa mengubah sistem checkout.
- Tidak ada credential Midtrans maupun request ke Midtrans pada Phase 4.

---

## 21. Daftar Endpoint REST API (47 Route pada `api/v1`)

- **Wishlist (Customer):** `GET /api/v1/wishlist`, `POST /api/v1/wishlist`, `DELETE /api/v1/wishlist/{productId}`
- **Cart (Customer):** `GET /api/v1/cart`, `POST /api/v1/cart/items`, `PATCH /api/v1/cart/items/{id}`, `DELETE /api/v1/cart/items/{id}`, `DELETE /api/v1/cart`
- **Checkout (Customer):** `POST /api/v1/checkout/preview`, `POST /api/v1/checkout`
- **Orders (Customer):** `GET /api/v1/orders`, `GET /api/v1/orders/{id}`, `POST /api/v1/orders/{id}/cancel`
- **Admin Orders (Read-Only):** `GET /api/v1/admin/orders`, `GET /api/v1/admin/orders/{id}`
- *(Seluruh 32 route Auth, Catalog, Media, Admin Category, Admin Product, dan Inventory Phase 1-3 tetap aktif).*

---

## 22. Composer Security Audit

- `composer validate --strict`: **PASS**
- `composer check-platform-reqs`: **PASS** (16/16 pada PHP 8.4.28)
- `composer audit`: **PASS** (`No security vulnerability advisories found.` - 0 advisory)

---

## 23. Hasil Laravel Test

- **Status:** **PASS**
- **Perintah:** `php artisan test` (pada `db_veloura_test` terisolasi)
- **Hasil:** **54 passed (429 assertions), 0 failed** dalam `7.07s`.
  - 47 test Phase 1-3 tetap `PASS`.
  - 6 feature test baru pada `CustomerTransactionPhase4Test` (wishlist, cart, server-side pricing, price change `409`, manipulation ignore, idempotency replay & conflict, cancellation idempotency, expiration `veloura:expire-orders`, ownership & RBAC isolation, admin read-only & `below_reserved_stock`).
  - 1 real two-connection concurrency test pada `ConcurrentCheckoutRaceTest` (dua proses PHP terpisah melawan stok 1 unit di MariaDB -> tepat 1 sukses, 1 `insufficient_stock`, 0 overselling).

---

## 24. Hasil Flutter Analyze

- **Status:** **PASS**
- **Perintah:** `flutter analyze --no-pub`
- **Hasil:** `No issues found! (ran in 20.7s)`

---

## 25. Hasil Flutter Test

- **Status:** **BLOCKED** (proxy loopback terminal Agent, bukan error kode).
- **Bukti aktual:** `WebSocketException: Connection to 'http://127.0.0.1:60459#' was not upgraded to websocket, HTTP status code: 403`.
- **Verifikasi lokal oleh pengguna:**
  ```powershell
  cd C:\xampp\htdocs\VELOURA
  flutter test --reporter expanded
  ```

---

## 26. Hasil Pengujian End-to-End

- **Status:** **PARTIAL** (seluruh alur transaksi backend, isolasi, idempotency, dan race condition telah lulus pada 54 automated tests; uji browser manual oleh pengguna mengikuti panduan Bagian 28 belum dijalankan).

---

## 27. Daftar File yang Dibuat dan Diubah

### File Baru (Backend)
- `backend/config/veloura.php`
- `backend/database/migrations/2026_12_09_000005_add_phase4_transaction_wishlist_and_midtrans_readiness.php`
- `backend/app/Models/Wishlist.php`
- `backend/app/Services/Transaction/PaymentGatewayInterface.php`
- `backend/app/Services/Transaction/CheckoutDomainException.php`
- `backend/app/Services/Transaction/InvoiceNumberGenerator.php`
- `backend/app/Services/Transaction/OrderReservationService.php`
- `backend/app/Console/Commands/ExpireOrdersCommand.php`
- `backend/app/Http/Resources/Api/V1/OrderResource.php`
- `backend/app/Http/Controllers/Api/V1/WishlistController.php`
- `backend/app/Http/Controllers/Api/V1/CartController.php`
- `backend/app/Http/Controllers/Api/V1/CheckoutController.php`
- `backend/app/Http/Controllers/Api/V1/OrderController.php`
- `backend/app/Http/Controllers/Api/V1/AdminOrderController.php`
- `backend/tests/Feature/CustomerTransactionPhase4Test.php`
- `backend/tests/Feature/ConcurrentCheckoutRaceTest.php`

### File Diubah (Backend)
- `backend/app/Models/Cart.php`
- `backend/app/Models/Order.php`
- `backend/app/Models/OrderItem.php`
- `backend/app/Models/Payment.php`
- `backend/routes/api.php`
- `backend/routes/console.php`

### File Baru (Flutter & Docs)
- `lib/data/models/checkout_preview_model.dart`
- `lib/data/repositories/wishlist_repository.dart`
- `lib/data/repositories/api_cart_repository.dart`
- `lib/data/repositories/api_order_repository.dart`
- `docs/finalization/06_customer_transaction_report.md`

### File Diubah (Flutter & Tests)
- `lib/core/network/api_client.dart`
- `lib/data/models/cart_item_model.dart`
- `lib/data/models/order_model.dart`
- `lib/data/repositories/cart_repository.dart`
- `lib/data/repositories/order_repository.dart`
- `lib/data/repositories/payment_repository.dart`
- `lib/features/customer/providers/wishlist_provider.dart`
- `lib/features/customer/providers/cart_provider.dart`
- `lib/features/customer/providers/order_provider.dart`
- `lib/features/admin/providers/admin_order_provider.dart`
- `lib/features/super_admin/providers/sa_order_provider.dart`
- `lib/features/customer/widgets/product_card_item.dart`
- `lib/features/customer/wishlist_screen.dart`
- `lib/features/customer/cart_screen.dart`
- `lib/features/customer/checkout_screen.dart`
- `lib/features/customer/payment_instruction_screen.dart`
- `lib/features/customer/customer_order_detail_screen.dart`
- `test/customer_screens_widget_test.dart`
- `test/tahap3_checkout_order_pickup_test.dart`

---

## 28. Kendala dan Tindakan Manual Pengguna

1. **Jalankan Flutter Test di Windows PowerShell lokal:**
   ```powershell
   cd C:\xampp\htdocs\VELOURA
   flutter test --reporter expanded
   ```
2. **Bersihkan cache konfigurasi/route Laravel di server lokal Anda (`127.0.0.1:8000`):**
   ```powershell
   $env:Path = "C:\tools\php84;C:\ProgramData\ComposerSetup\bin;$env:Path"
   cd C:\xampp\htdocs\VELOURA\backend
   php artisan optimize:clear
   ```
3. **Pengujian Kedaluwarsa Reservasi (Opsional saat local dev):**
   Jalankan `php artisan veloura:expire-orders` atau `php artisan schedule:work` di PowerShell lokal.
4. **Konfigurasi Informasi Toko (Opsional):**
   Tambahkan `VELOURA_STORE_ADDRESS`, `VELOURA_STORE_PHONE`, dan `VELOURA_STORE_HOURS` pada `backend/.env` jika ingin menampilkan alamat & jam operasional resmi toko pada halaman Checkout.
5. **Panduan Uji End-to-End Browser:**
   - **Customer:** Login -> simpan produk ke Wishlist -> refresh browser (pastikan tetap ada) -> tambah varian ke Keranjang -> ubah quantity -> refresh browser -> buka Checkout (pastikan `Biaya Layanan QRIS: Gratis (Rp 0)`) -> Buat Pesanan -> cek invoice `VLR-...`, pesan integrasi QRIS, status `Menunggu Pembayaran` -> cek tabel `orders`, `order_items`, `product_variants.reserved_stock` di phpMyAdmin -> klik `Batalkan Pesanan` -> cek `reserved_stock` kembali ke 0 sementara `stock` fisik tetap.
   - **Admin Toko:** Login di `/admin-login` -> cek daftar pesanan nyata -> pastikan pesanan `unpaid` tidak menambah total uang masuk toko -> cek stok fisik/reservasi sebelum dan sesudah pembatalan Customer.
   - **Keamanan:** Uji dengan 2 akun Customer berbeda untuk memastikan wishlist, keranjang, dan riwayat pesanan terpisah total.

---

## 29. Status Kesiapan Phase 5 - Midtrans Payment Gateway

- **Status:** **SIAP (`PASS` secara arsitektur & database; menunggu verifikasi E2E browser pengguna)**.
- Fondasi `orders`, `order_items`, `payments` (Midtrans columns), `invoice_sequences`, `PaymentGatewayInterface`, `OrderReservationService`, dan `veloura:expire-orders` telah siap untuk diintegrasikan dengan Midtrans Core API QRIS dan webhook verifikasi signature pada Phase 5 tanpa perlu membangun ulang checkout.
