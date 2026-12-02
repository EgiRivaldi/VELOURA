# MASTER PROJECT AUDIT — FINALISASI APLIKASI VELOURA

**Proyek:** VELOURA — E-Commerce Fashion Berbasis Mobile dengan Sistem Click & Collect  
**Workspace:** `c:\xampp\htdocs\VELOURA`  
**Tanggal Audit:** 1 Desember 2026  
**Status Dokumen:** Audit Menyeluruh & Perencanaan Finalisasi (Read-Only, Tanpa Perubahan Kode/Database)

---

## 1. Ringkasan Kondisi Aplikasi Terkini

Aplikasi **VELOURA** (sebelumnya **Twinslady Kedaton**) saat ini berada pada kondisi **front-end Flutter yang matang secara UI/UX dan alur simulasi**, namun **belum terhubung ke backend REST API maupun database produksi**.

- **Frontend Flutter:** Menggunakan arsitektur feature-first (`lib/core`, `lib/data`, `lib/features`) dengan `flutter_riverpod` (`^2.6.1`), `go_router` (`^15.1.2`), `google_fonts` (`^6.2.1`), `shimmer` (`^3.0.0`), dan `http` (`^1.6.0`). Seluruh alur utama 3 role (Customer, Admin Toko, Super Admin) berjalan lancar di atas **7 Mock Repository** in-memory. `flutter analyze` bersih (`No issues found!`) dan **101/101 unit & widget test lulus**.
- **Backend Laravel:** Menggunakan **Laravel Framework 9.52.23** di atas **PHP 8.0.30** (yang sudah End-of-Life secara dukungan keamanan) dengan `laravel/sanctum` (`^2.14`). Implementasi API saat ini baru mencakup fondasi **Tahap 4B** (`AuthController`, `CategoryController`, `ProductController`, middleware `EnsureUserHasRole`, dan 10 model Eloquent), sehingga **endpoint transaksi inti (keranjang, checkout, pembayaran, pickup code, manajemen produk admin, notifikasi, laporan)** belum tersedia.
- **Database MariaDB:** Layanan MySQL/MariaDB lokal pada port `3306` saat audit dijalankan dalam kondisi **tidak aktif** (`ERROR 2002 (HY000): Can't connect to MySQL server on 'localhost' (10061)`). Skema database tersimpan pada dump `database/backup_db_twinslady.sql` (9 tabel inti) dan 3 file migrasi tambahan (`product_variants`, kolom operasional, foreign key).

---

## 2. Status Rebranding VELOURA

| Elemen Branding | Status | Lokasi & Keterangan Terverifikasi |
| :--- | :--- | :--- |
| Identitas Global & Konstanta | **COMPLETE** | `lib/core/constants/app_constants.dart` (`VELOURA`, `VELOURA – Click & Collect Fashion`, `Click & Collect Fashion`). |
| Splash Screen & Video Intro | **COMPLETE** | `lib/features/auth/splash_screen.dart`, `lib/core/widgets/intro_video_widget_web.dart` (memutar `veloura_intro_transparan.webm` / `veloura_intro.mp4` dengan fallback `veloura_logo.png`). |
| Logo & Animasi Masuk Akun | **COMPLETE** | `assets/branding/veloura_logo.png`, `veloura_logo_mark.png`, `veloura_icon.png`, `lib/core/widgets/app_logo_widget.dart`, `lib/features/auth/login_transition_screen.dart`. |
| App Icon & Platform Config | **COMPLETE** | `web/index.html`, `web/manifest.json`, `web/favicon.png`, `web/icons/*`, `android/app/src/main/AndroidManifest.xml`, `android/.../mipmap-*`, `ios/Runner/Info.plist`, `ios/.../AppIcon.appiconset/*`, `windows/runner/main.cpp`, `windows/runner/Runner.rc`. |
| UI Customer, Admin, Super Admin & Notifikasi | **COMPLETE** | Seluruh teks nama toko, sapaan, promo, empty state, checkout, bantuan, syarat & ketentuan, serta notifikasi 3 role telah memakai **VELOURA**. |
| Prefix Invoice & Pickup Code (`TWL-`) | **PARTIAL / DISENGAJA** | `lib/data/repositories/order_repository.dart`, `admin_orders_page.dart`, `customer_order_detail_screen.dart`, `customer_pickup_code_screen.dart`, `help_screen.dart` masih memakai `TWL-` demi keselarasan kontrak Tahap 4A & test existing. Disarankan migrasi ke `VLR-` serentak dengan backend. |
| Identifier Teknis Internal | **DISENGAJA TETAP** | `pubspec.yaml` (`name: twinslady_kedaton`), `MainActivity.kt` (`com.twinslady.twinslady_kedaton`), `typedef TwinsladyApp = VelouraApp` di `lib/main.dart`, dan database `db_twinslady` dipertahankan agar tidak merusak import & build. |
| Data Bisnis & Aset Eksternal (Perlu Validasi Hak Pakai / Legal HKI) | **PERLU REVIEW** | 1. Alamat toko demo: `Jl. Teuku Umar No. 12, Kedaton, Bandar Lampung` / referensi `Mall Boemi Kedaton` (`app_constants.dart`, `address_screen.dart`, `checkout_screen.dart`, `help_screen.dart`).<br>2. Nomor telepon/WA demo: `0812-3456-7890`, `(0721) 789012`, `08123456789` (`help_screen.dart`, `auth_repository.dart`).<br>3. Foto produk eksternal dari `images.unsplash.com` pada `order_repository.dart` dan `product_repository.dart`.<br>4. Aset lama tidak aktif masih tersisa di disk (`assets/images/logo.png`, `assets/images/twins_lady_intro.*`, `web/twins_lady_intro.*`).<br>5. Beberapa komentar & string command test backend (`backend/routes/api.php`, `backend/app/Console/Commands/TestApiEndpoints.php`, `backend/database/seeders/DatabaseSeeder.php`) masih menyebut `Twinslady`. |

---

## 3. Status Fitur Customer

| No | Fitur | Status | Lokasi File Utama | Keterangan & Bukti Pengujian |
| :--- | :--- | :--- | :--- | :--- |
| 1 | Splash Screen & Intro Video | **COMPLETE** | `lib/features/auth/splash_screen.dart`, `lib/core/widgets/intro_video_widget_*.dart` | Teruji di `test/widget_test.dart` (passed). |
| 2 | Animasi Masuk Akun | **COMPLETE** | `lib/features/auth/login_transition_screen.dart`, `lib/core/router/app_router.dart` | Teruji di `test/login_transition_test.dart` (3 test passed). |
| 3 | Login Email & Password | **MOCK** | `lib/features/auth/login_screen.dart`, `lib/data/repositories/auth_repository.dart` | `MockAuthRepository.login` menerima password non-kosong apa pun tanpa hash/API. |
| 4 | Registrasi Akun | **MOCK** | `lib/features/auth/register_screen.dart`, `lib/data/repositories/auth_repository.dart` | Simpan in-memory; hilang saat refresh/restart. Teruji UI di `test/register_screen_test.dart`. |
| 5 | Google Login | **UI ONLY** | `lib/features/auth/login_screen.dart:172`, `register_screen.dart:202` | Menampilkan SnackBar `"belum terintegrasi"`. |
| 6 | Facebook Login | **UI ONLY** | `lib/features/auth/login_screen.dart:178`, `register_screen.dart:208` | Menampilkan SnackBar `"belum terintegrasi"`. |
| 7 | Login & Registrasi No. HP | **UI ONLY** | `lib/features/auth/login_screen.dart:184`, `register_screen.dart:214` | Menampilkan SnackBar `"belum terintegrasi"`. |
| 8 | Lupa Password | **UI ONLY** | `lib/features/auth/login_screen.dart:140` | Menampilkan SnackBar `"Fitur lupa password belum tersedia"`. |
| 9 | Beranda Customer | **MOCK** | `lib/features/customer/customer_home_page.dart` | Data dari `MockProductRepository`. Bebas overflow di 320dp–390dp (`audit_and_fixes_tahap2_test.dart`). |
| 10 | Pencarian Produk | **MOCK** | `lib/features/customer/customer_home_page.dart`, `customer_categories_page.dart` | In-place search & Escape shortcut teruji di `test/home_glass_search_test.dart`. |
| 11 | Filter Kategori & Urutkan | **MOCK** | `lib/features/customer/customer_categories_page.dart`, `product_provider.dart` | Filter 4 kategori + sorting harga teruji di `test/product_catalog_test.dart`. |
| 12 | Detail Produk & Varian | **MOCK** | `lib/features/customer/product_detail_screen.dart` | Pemilihan ukuran & warna + validasi stok habis teruji di `test/customer_screens_widget_test.dart`. |
| 13 | Wishlist | **MOCK** | `lib/features/customer/wishlist_screen.dart`, `providers/wishlist_provider.dart` | State in-memory (`StateNotifier`), teruji di `test/profile_screens_test.dart`. |
| 14 | Keranjang Belanja | **MOCK** | `lib/features/customer/cart_screen.dart`, `data/repositories/cart_repository.dart` | Isolasi per user & batas stok teruji di `test/cart_repository_and_state_test.dart`. |
| 15 | Checkout Click & Collect | **MOCK** | `lib/features/customer/checkout_screen.dart`, `data/repositories/order_repository.dart` | Reservasi stok & rollback atomik in-memory teruji di `test/tahap3_checkout_order_pickup_test.dart`. |
| 16 | Pembayaran & Verifikasi | **MOCK** | `lib/features/customer/payment_instruction_screen.dart`, `data/repositories/payment_repository.dart` | Simulasi QRIS/VA/DANA + upload bukti bayar dummy (`https://demo-proof.test/receipt.jpg`). |
| 17 | Riwayat Pesanan | **MOCK** | `lib/features/customer/customer_orders_page.dart` | Filter status pesanan berjalan di atas `MockOrderRepository`. |
| 18 | Tracking Status Pesanan | **MOCK** | `lib/features/customer/customer_order_detail_screen.dart` | Stepper status + proteksi akses ID order user lain teruji di `test/audit_and_fixes_tahap3_test.dart`. |
| 19 | Pickup Code & Tiket QR | **MOCK** | `lib/features/customer/customer_pickup_code_screen.dart` | Tampil saat status `siap_diambil`, teruji di `test/tahap3_checkout_order_pickup_test.dart`. |
| 20 | Notifikasi Customer | **MOCK** | `lib/features/customer/customer_notifications_page.dart`, `notification_repository.dart` | Notifikasi dinamis per user & unread badge teruji di `tahap3_checkout_order_pickup_test.dart`. |
| 21 | Edit Profil | **MOCK** | `lib/features/customer/edit_profile_screen.dart` | Mengubah `currentUserProvider` in-memory + picker gambar web (`device_image_picker_web.dart`). |
| 22 | Alamat & Lokasi Pengambilan | **MOCK** | `lib/features/customer/address_screen.dart`, `providers/address_provider.dart` | CRUD alamat in-memory + info titik ambil toko fisik. Teruji di `test/profile_screens_test.dart`. |
| 23 | Pengaturan | **MOCK** | `lib/features/customer/settings_screen.dart` | Toggle notifikasi lokal (state belum dipersist ke storage/API) + dialog S&K/Privasi. |
| 24 | Bantuan & FAQ | **COMPLETE** (Statis) | `lib/features/customer/help_screen.dart` | FAQ interaktif berjalan; tombol WA/Telepon menampilkan SnackBar info nomor demo. |

---

## 4. Status Fitur Admin Toko

| No | Fitur | Status | Lokasi File Utama | Keterangan & Bukti Pengujian |
| :--- | :--- | :--- | :--- | :--- |
| 1 | Dashboard Operasional | **MOCK** | `lib/features/admin/admin_dashboard_page.dart` | Ringkasan metrik & daftar pesanan masuk dari `MockOrderRepository`. |
| 2 | Tambah Produk | **MOCK** | `lib/features/admin/add_product_screen.dart`, `admin_product_provider.dart` | Validasi form & tambah produk ke `MockProductRepository`. Teruji di `test/admin_products_test.dart`. |
| 3 | Edit Produk Lengkap | **PARTIAL** | `lib/features/admin/admin_products_page.dart:57` | Hanya tersedia dialog **Ubah Stok Produk** (`_showAdjustStockDialog`). Form edit nama, harga, deskripsi, kategori, dan foto produk belum ada. |
| 4 | Hapus / Nonaktifkan Produk | **PARTIAL** | `lib/features/admin/admin_products_page.dart:230,629` | Hapus produk (`deleteProduct`) tersedia; toggle nonaktif (`isAvailable = false`) tanpa menghapus belum ada di UI. |
| 5 | Upload Foto Produk | **MOCK / PARTIAL** | `lib/features/admin/add_product_screen.dart`, `device_image_picker_web.dart` | Hanya membaca gambar menjadi base64 data URL di browser/memori; belum ada upload multipart ke server; `device_image_picker_stub.dart` untuk mobile masih stub 1px PNG. |
| 6 | Pengelolaan Kategori | **MISSING** | `lib/data/repositories/category_repository.dart` | Tidak ada UI admin untuk tambah/ubah/hapus kategori; daftar kategori di `AdminProductsPage` di-hardcode. |
| 7 | Pengelolaan Varian | **PARTIAL** | `lib/features/admin/add_product_screen.dart` | Input ukuran/warna masih berupa teks koma (`sizes`, `colors`), belum mengelola tabel relasional `product_variants` (stok per varian). |
| 8 | Pengelolaan Stok | **MOCK** | `lib/features/admin/admin_products_page.dart:57`, `admin_product_provider.dart:76` | Quick adjust stok total in-memory teruji di `test/admin_products_test.dart`. |
| 9 | Verifikasi Pembayaran | **MOCK** | `lib/features/admin/admin_orders_page.dart:255`, `admin_order_provider.dart` | Verifikasi/tolak pembayaran in-memory teruji di `test/tahap3_checkout_order_pickup_test.dart`. |
| 10 | Pengelolaan Pesanan | **MOCK** | `lib/features/admin/admin_orders_page.dart` | Filter status & update status pesanan berjalan via `MockOrderRepository`. |
| 11 | Penandaan Siap Diambil | **MOCK** | `lib/features/admin/admin_orders_page.dart`, `order_repository.dart` | Menerbitkan kode pickup unik & mengirim notifikasi customer/admin. |
| 12 | Validasi Pickup Code | **MOCK** | `lib/features/admin/admin_orders_page.dart:27,364` | Input manual kode pickup + cek status `siap_diambil` berjalan in-memory. |
| 13 | QR Code Scanner | **MISSING** | `lib/features/admin/admin_orders_page.dart:347` | Hanya ikon dekoratif `Icons.qr_code_scanner_rounded`; belum ada kamera/library scanner (`mobile_scanner` / `qr_code_scanner`). |
| 14 | Konfirmasi Penyerahan Barang | **MOCK** | `lib/features/admin/admin_orders_page.dart:80` | Bottom sheet konfirmasi serah terima & perubahan status ke `selesai`. |
| 15 | Notifikasi Admin | **MOCK** | `lib/features/admin/admin_notifications_page.dart` | Menampilkan notifikasi role admin dari `MockNotificationRepository`. |
| 16 | Profil Admin | **PARTIAL** | `lib/features/admin/admin_profile_page.dart` | Hanya menampilkan nama, badge `Admin Toko`, dan tombol `Keluar`; belum ada edit profil/ganti password. |

---

## 5. Status Fitur Super Admin

| No | Fitur | Status | Lokasi File Utama | Keterangan & Bukti Pengujian |
| :--- | :--- | :--- | :--- | :--- |
| 1 | Dashboard Pemilik | **MOCK** | `lib/features/super_admin/sa_dashboard_page.dart`, `sa_order_provider.dart` | Metrik total pesanan, pembayaran terverifikasi, dan nominal berasal dari `MockOrderRepository`. |
| 2 | Penambahan Akun Admin Toko | **MOCK** | `lib/features/super_admin/sa_store_admins_page.dart`, `sa_store_admins_provider.dart` | Hanya input nama staf lalu membuat objek in-memory (`@veloura.test`) tanpa password dan tidak tersimpan ke `AuthRepository`/DB. Teruji di `test/sa_store_admins_test.dart`. |
| 3 | Pengelolaan Akun Admin Toko | **PARTIAL** | `lib/features/super_admin/sa_store_admins_page.dart` | Hanya bisa tambah & hapus dari state lokal; belum bisa edit profil, reset password, atau nonaktifkan akun. |
| 4 | Monitoring Pembayaran | **MOCK** | `lib/features/super_admin/sa_payments_page.dart` | Filter & daftar transaksi pembayaran dari `MockOrderRepository`. |
| 5 | Pengelolaan Metode Pembayaran | **MISSING** | `lib/data/repositories/payment_repository.dart` | Daftar metode pembayaran (QRIS, BCA VA, DANA) di-hardcode di `MockPaymentRepository`; belum ada UI/API CRUD untuk Super Admin. |
| 6 | Laporan Penjualan | **UI ONLY** | `lib/features/super_admin/sa_reports_page.dart` | Hanya berisi 18 baris `EmptyState` (`"Belum ada laporan"`). |
| 7 | Grafik Penjualan | **MISSING** | `lib/features/super_admin/sa_reports_page.dart` | Belum diimplementasikan. |
| 8 | Rekap Produk Terlaris | **MISSING** | `lib/features/super_admin/sa_reports_page.dart` | Belum diimplementasikan. |
| 9 | Ekspor Laporan PDF & Excel | **MISSING** | `pubspec.yaml`, `sa_reports_page.dart` | Belum ada dependency PDF/Excel maupun generator laporan di frontend/backend. |
| 10 | Notifikasi Super Admin | **MOCK** | `lib/features/super_admin/sa_notifications_page.dart` | Data dari `MockNotificationRepository`. |
| 11 | Profil Super Admin | **PARTIAL** | `lib/features/super_admin/sa_profile_page.dart` | Hanya menampilkan nama, badge `Super Admin`, dan tombol `Keluar`. |

---

## 6. Status Backend Laravel

| Aspek | Status | Detail Hasil Pemeriksaan |
| :--- | :--- | :--- |
| Versi PHP & Keamanan | **RISIKO TINGGI** | `PHP 8.0.30 (cli)`. PHP 8.0 telah mencapai **End-of-Life (EOL)** sejak November 2023 sehingga tidak lagi menerima security patch resmi. |
| Versi Laravel | **RISIKO TINGGI** | `Laravel Framework 9.52.23` (EOL sejak Februari 2024). |
| Composer & Dependency | **BUG / RENTAN** | `composer check-platform-reqs` lulus untuk PHP 8.0.30, tetapi `composer audit` menemukan **24 security advisories pada 7 package** (termasuk **Critical** `CVE-2026-114509` pada `laravel/framework` — TokenGuard auth bypass) dan 1 abandoned package (`fruitcake/laravel-cors`). |
| Migration | **PARTIAL** | Hanya ada 4 migration bawaan Laravel (`users`, `password_resets`, `failed_jobs`, `personal_access_tokens`) + 3 migration Tahap 4A (`product_variants`, kolom operasional, FK). **Tabel inti lainnya (`categories`, `products`, `carts`, `orders`, `order_items`, `payment_methods`, `payments`, `notifications`) tidak memiliki migration create-table** dan bergantung pada import manual `database/backup_db_twinslady.sql`. |
| Foreign Key & Constraint | **PARTIAL** | Migration `2026_11_11_000003` menambahkan FK `id_variant` pada `carts` dan `order_items`; integritas penuh baru aktif bila SQL backup + 3 migration sudah dieksekusi di MariaDB. |
| REST API (`routes/api.php`) | **PARTIAL** | Baru tersedia: `POST /v1/auth/register`, `POST /v1/auth/login`, `GET /v1/auth/me`, `POST /v1/auth/logout`, `GET /v1/categories`, `GET /v1/categories/{id}`, `GET /v1/products`, `GET /v1/products/{id}`, serta `/v1/admin/ping` & `/v1/super-admin/ping`. Endpoint Cart, Order, Checkout, Payment, Pickup, Admin CRUD, Super Admin, dan Notifications **MISSING**. |
| Laravel Sanctum & Token Sesi | **PARTIAL** | `AuthController` menerbitkan token Sanctum dengan ability `["role:{$user->role}"]` dan mencabut token saat logout. Namun belum ada refresh/expiration policy maupun rate limiting khusus login/register. |
| Password Hashing | **COMPLETE** | Menggunakan `Hash::make()` (Bcrypt) saat register dan `Hash::check()` saat login di `AuthController.php`. |
| Role-Based Access Control | **COMPLETE (Fondasi)** | Middleware `EnsureUserHasRole` (`role:admin,super_admin`, `role:super_admin`) menolak unauthenticated (`401`) dan unauthorized role (`403`); registrasi publik memaksa `role = 'customer'`. |
| Validasi Input | **COMPLETE (Auth)** | `AuthController` memakai `Validator::make` dengan aturan ketat (`email` unik, `password` min 8 & `confirmed`). |
| Penyimpanan Gambar | **MISSING** | Belum ada endpoint upload file/gambar maupun konfigurasi `storage:link` untuk produk dan bukti bayar. |
| Persistensi, Checkout, Reservasi Stok, Idempotensi, Keamanan Pembayaran, Pickup Code | **MISSING** | Belum ada controller maupun service backend untuk transaksi order, `SELECT ... FOR UPDATE` reservasi stok, idempotency key, upload/verifikasi bukti pembayaran, maupun generator CSPRNG pickup code. |

---

## 7. Status Database MariaDB

- **Status Koneksi Saat Audit:** **TIDAK AKTIF** (`ERROR 2002 (HY000): Can't connect to MySQL server on 'localhost' (10061)`). Layanan MariaDB di XAMPP belum dijalankan.
- **Konfigurasi Lingkungan:** `backend/.env` mengarah ke `DB_CONNECTION=mysql`, `DB_HOST=127.0.0.1`, `DB_PORT=3306`, `DB_DATABASE=db_twinslady_dev` *(detail kredensial tidak ditampilkan demi keamanan)*.
- **Skema Tersedia di Repo:**
  - `database/backup_db_twinslady.sql`: Berisi 9 tabel (`carts`, `categories`, `notifications`, `order_items`, `orders`, `payment_methods`, `payments`, `products`, `users`).
  - `backend/database/migrations/2026_11_11_*`: Menambahkan `product_variants`, kolom operasional (`reserved_stock`, `id_variant`, `payment_status`, `pickup_code`, dll.), dan FK varian.
  - `backend/database/seeders/DatabaseSeeder.php`: Seeder akun demo (`owner@twinslady.test`, `admin@twinslady.test`, `customer@twinslady.test`), 4 kategori, dan produk + varian awal.
- **Isolasi Pengujian Backend:** `backend/phpunit.xml` mengomentari `DB_CONNECTION=sqlite` dan `DB_DATABASE=:memory:`, serta tidak ada `backend/.env.testing`. Oleh karena itu **`php artisan test` TIDAK dijalankan** guna mencegah risiko menyentuh database lokal `db_twinslady_dev` / `db_twinslady`.

---

## 8. Status Integrasi Flutter dengan API

**Status:** **BELUM TERINTEGRASI (0% HTTP/API, 100% MOCK).**

Pemeriksaan seluruh file di `lib/data/repositories/` membuktikan bahwa tidak ada satu pun repository yang mengimpor `package:http` atau memanggil `http://127.0.0.1:8000/api/v1`:
- `auth_repository.dart` -> `MockAuthRepository`
- `cart_repository.dart` -> `MockCartRepository`
- `category_repository.dart` -> `MockCategoryRepository`
- `notification_repository.dart` -> `MockNotificationRepository`
- `order_repository.dart` -> `MockOrderRepository`
- `payment_repository.dart` -> `MockPaymentRepository`
- `product_repository.dart` -> `MockProductRepository`

Package `http: ^1.6.0` sudah terdaftar di `pubspec.yaml`, namun belum ada `ApiClient`, interceptor token Sanctum, penyimpanan token persisten (`flutter_secure_storage` / `shared_preferences`), maupun implementasi `*ApiRepository`.

---

## 9. Daftar Bug dan Risiko Keamanan

### Risiko Keamanan Kritis & Tinggi
1. **[CRITICAL — Backend Dependency]** `composer audit` mendeteksi **24 advisories pada 7 package**, termasuk **CVE-2026-114509** (`TokenGuard` authentication bypass pada `laravel/framework`).
2. **[HIGH — Platform EOL]** Backend berjalan di **PHP 8.0.30** dan **Laravel 9.52.23** yang keduanya sudah End-of-Life tanpa pembaruan keamanan resmi.
3. **[HIGH — Auth Mock di Client]** `MockAuthRepository.login` menerima password non-kosong apa pun untuk akun demo, dan `LoginScreen` menyediakan tombol bypass langsung ke role `Admin` & `Super Admin` (`Mode Demo`). Tombol demo tersebut **wajib dinonaktifkan pada build produksi**.
4. **[HIGH — Database Testing Tidak Terisolasi]** `backend/phpunit.xml` mengomentari konfigurasi SQLite `:memory:`, berisiko menimpa database dev/existing jika `php artisan test` dijalankan sembarangan.
5. **[MEDIUM — Upload Gambar Base64 di Memori]** `device_image_picker_web.dart` menyimpan gambar sebagai data URL base64 di state Flutter; untuk produksi perlu validasi MIME/ukuran di backend dan penyimpanan file/object storage.

### Bug / Celah Fungsional
1. **Admin Toko tidak bisa mengedit detail produk** (hanya ubah stok) dan tidak bisa menonaktifkan produk tanpa menghapus.
2. **Penambahan Admin Toko di Super Admin terputus dari Auth:** Akun yang dibuat di `StoreAdminsNotifier` tidak masuk ke `MockAuthRepository` sehingga tidak bisa dipakai login.
3. **Device image picker non-web (`device_image_picker_stub.dart`)** masih mengembalikan gambar 1x1 pixel statis; pada perangkat Android/iOS asli fitur pilih foto galeri/kamera belum berfungsi (`image_picker` belum terpasang).
4. **QR Code Scanner belum tersedia:** Kasir hanya bisa mengetik kode pickup secara manual.
5. **Halaman Laporan Super Admin (`SAReportsPage`) kosong**, hanya menampilkan `EmptyState`.
6. **Ketidakcocokan nama database di `.env` (`db_twinslady_dev`) vs backup (`db_twinslady`)** serta layanan MariaDB belum berjalan.

---

## 10. Daftar Fitur yang Masih Dummy atau Mock

1. **Autentikasi & Sesi:** Login email/password, register, logout, serta seluruh akun demo (`customer@demo.test`, `admin@demo.test`, `superadmin@demo.test`).
2. **Social Auth & Lupa Password:** Google, Facebook, Nomor HP, dan Lupa Password.
3. **Katalog, Kategori & Stok:** Seluruh daftar produk, kategori, dan perubahan stok admin berada di memori (`MockProductRepository`, `MockCategoryRepository`).
4. **Keranjang & Wishlist:** Disimpan di list in-memory, hilang saat aplikasi ditutup/refresh.
5. **Checkout, Pembayaran & Pickup Code:** Simulasi QRIS (`NMID-VELOURA-DEMO-*`), Virtual Account (`DEMO-8808...`), DANA, upload bukti bayar dummy, dan penerbitan pickup code lokal.
6. **Manajemen Admin Toko oleh Super Admin:** Daftar staf hanya berada di `StoreAdminsNotifier`.
7. **Notifikasi 3 Role & Pengaturan:** Seed notifikasi lokal & toggle pengaturan yang tidak persisten.
8. **Kontak Bantuan & Data Toko Demo:** Nomor WA `0812-3456-7890`, telepon `(0721) 789012`, dan URL foto produk Unsplash.

---

## 11. Hasil Pengujian Aktual

| Pemeriksaan | Hasil | Detail |
| :--- | :--- | :--- |
| `flutter analyze` | **PASSED** | `No issues found!` (0 error, 0 warning, 0 info). |
| `flutter test --reporter expanded` | **PASSED (101/101)** | Seluruh 16 file test lulus (auth, katalog, keranjang, checkout/pickup, profil, admin produk, super admin, animasi transisi, responsive overflow 320dp–430dp). |
| `C:\xampp\php\php.exe C:\xampp\php\composer.phar check-platform-reqs` | **PASSED** | Seluruh ekstensi PHP yang dibutuhkan `vendor/` terpenuhi pada PHP 8.0.30. |
| `C:\xampp\php\php.exe C:\xampp\php\composer.phar audit` | **FAILED (Exit 1)** | Ditemukan **24 security advisories pada 7 package** + 1 abandoned package (`fruitcake/laravel-cors`). |
| Koneksi MariaDB (`mysql.exe -u root -e "SHOW DATABASES;"`) | **FAILED** | `ERROR 2002 (HY000): Can't connect to MySQL server on 'localhost' (10061)` — service MySQL/MariaDB XAMPP belum berjalan. |
| `php artisan test` | **NOT VERIFIED (DITAHAN)** | Sengaja tidak dijalankan karena `phpunit.xml` belum terisolasi (SQLite `:memory:` dikomentari) dan server MariaDB belum aktif. |

---

## 12. Roadmap Penyelesaian Berdasarkan Prioritas

### P0 — Kritis dan Menghambat Fungsi Utama (Wajib untuk MVP Nyata)
1. **Aktivasi & Verifikasi Database MariaDB Lokal:** Nyalakan service MySQL/MariaDB di XAMPP, pastikan `db_twinslady` / `db_twinslady_dev` terimport dengan benar, dan jalankan migrasi Tahap 4A + seeder.
2. **Isolasi Environment Testing Backend & Upgrade Keamanan:** Aktifkan DB testing terpisah (`sqlite :memory:` atau `db_veloura_test`), jalankan `php artisan test` & `php artisan test:api`, serta rencanakan upgrade PHP 8.2+/Laravel 11+ untuk menutup 24 CVE `composer audit`.
3. **Implementasi Endpoint Transaksi Inti di Laravel (`/api/v1`):**
   - Cart CRUD (`/carts`)
   - Checkout atomik + reservasi stok `SELECT ... FOR UPDATE` + idempotency key (`/orders`)
   - Pembayaran & upload bukti bayar (`/payments/{id}/proof`, verifikasi admin)
   - Pickup code CSPRNG & serah terima (`/admin/orders/{id}/ready`, `/admin/orders/validate-pickup`, `/admin/orders/{id}/handover`)
   - Notifikasi (`/notifications`)
4. **Integrasi Flutter HTTP Client & Repository API:** Buat `ApiClient` (package `http` + Sanctum Bearer token + error handling) dan implementasikan `*ApiRepository` untuk menggantikan 7 Mock Repository secara bertahap (dimulai dari Auth, Categories, Products, lalu Cart & Orders), serta sembunyikan tombol demo role pada build produksi.

### P1 — Fitur Utama yang Wajib Diselesaikan (MVP Lengkap)
1. **Admin Toko — Edit Produk Lengkap, Nonaktifkan Produk & Kelola Varian:** Tambahkan form edit produk (nama, harga, kategori, deskripsi, toggle `isAvailable`, dan manajemen stok per varian).
2. **Upload Foto Produk & Bukti Bayar Nyata:** Implementasikan endpoint upload gambar di Laravel (`storage/app/public`) dan pasang `image_picker` di Flutter agar berjalan di Android/iOS maupun Web.
3. **Super Admin — Kelola Akun Admin Toko Terhubung API:** Hubungkan `SAStoreAdminsPage` ke backend agar akun admin baru benar-benar tersimpan di tabel `users` dan bisa digunakan login.
4. **Super Admin — Laporan Penjualan & Metode Pembayaran:** Bangun halaman `SAReportsPage` (ringkasan omzet, jumlah pesanan, produk terlaris) dan manajemen `payment_methods` di backend/frontend.

### P2 — Penyempurnaan Pengalaman Pengguna
1. **QR Code Scanner Kasir:** Integrasikan scanner kamera (`mobile_scanner`) pada `AdminOrdersPage` untuk memindai tiket pickup customer.
2. **Ekspor Laporan PDF & Excel:** Tambahkan ekspor laporan penjualan untuk Super Admin.
3. **Persistensi Profil, Alamat, Wishlist & Pengaturan:** Sinkronkan profil, foto avatar, wishlist, alamat, dan preferensi notifikasi ke backend / local storage.
4. **Perbaikan Audit Antislop & Branding Minor:** Perbaiki rasio kontras subjudul login/register, tambahkan `lang="id"` di `web/index.html`, dan migrasikan prefix kode `TWL-` ke `VLR-` serentak di frontend + backend + test.

### P3 — Fitur Tambahan dan Pengembangan Lanjutan (Membutuhkan Layanan Eksternal / Dapat Ditunda)
1. **OAuth & OTP (Layanan Eksternal):** Google Sign-In, Facebook Login, Login/Register No. HP via OTP (Firebase Auth / WhatsApp Gateway), dan Lupa Password via SMTP/Mailgun.
2. **Payment Gateway Real-Time (Layanan Eksternal):** Integrasi Midtrans / Xendit untuk verifikasi QRIS & Virtual Account otomatis via webhook.
3. **Push Notification (Layanan Eksternal):** Firebase Cloud Messaging (FCM) untuk notifikasi status pesanan real-time.
4. **Pembersihan Aset & Legalitas HKI:** Ganti seluruh foto produk Unsplash dengan foto produk asli VELOURA, perbarui alamat toko & nomor kontak resmi, hapus aset lama `twins_lady_intro.*` / `assets/images/logo.png`, dan finalisasi Application ID produksi.

---

## 13. Rekomendasi Tahap Implementasi Berikutnya

Untuk meminimalkan risiko regresi, implementasi disarankan berjalan bertahap:
1. **Tahap 5A (Kesiapan Backend & Keamanan):** Nyalakan MariaDB XAMPP, verifikasi skema + seed, isolasi `phpunit.xml`, dan lengkapi endpoint REST API Laravel untuk Cart, Order, Payment, Pickup, Admin Product CRUD, dan Notifications beserta Feature Test PHPUnit.
2. **Tahap 5B (Integrasi Flutter ↔ Laravel Auth & Katalog):** Bangun `ApiClient` + token storage di Flutter, hubungkan `AuthRepository`, `CategoryRepository`, dan `ProductRepository` ke `http://127.0.0.1:8000/api/v1` sambil menjaga `Mock*Repository` tetap tersedia untuk unit/widget test.
3. **Tahap 5C (Integrasi Transaksi End-to-End & Fitur Admin/Super Admin):** Hubungkan Cart, Checkout, Payment, Pickup Code, Edit Produk, Laporan Penjualan, dan Upload Gambar nyata.
4. **Tahap 5D (Hardening & Persiapan HKI):** Upgrade PHP/Laravel untuk menutup CVE, ganti aset foto/kontak resmi VELOURA, uji regresi menyeluruh di Web & Android, lalu siapkan paket dokumentasi pengajuan HKI.

---

## 14. Daftar Kendala dan Kebutuhan Konfigurasi Pengguna

Hal-hal yang memerlukan tindakan atau keputusan dari pemilik proyek sebelum tahap implementasi dimulai:
1. **Menyalakan Layanan MySQL/MariaDB di XAMPP:** Saat ini port `3306` tidak aktif; mohon nyalakan modul MySQL di XAMPP Control Panel dan konfirmasi apakah database yang ingin dipakai adalah `db_twinslady` atau `db_twinslady_dev`.
2. **Kebijakan Upgrade PHP & Laravel:** XAMPP saat ini memakai PHP 8.0.30 (EOL) dan Laravel 9 (EOL, memiliki CVE critical di `composer audit`). Perlu konfirmasi apakah lingkungan XAMPP akan di-upgrade ke PHP 8.2+ agar bisa naik ke Laravel 11/12.
3. **Data Resmi Bisnis untuk HKI & Produksi:**
   - Alamat toko fisik resmi VELOURA (apakah tetap `Jl. Teuku Umar No. 12, Kedaton, Bandar Lampung` atau alamat baru).
   - Nomor WhatsApp & telepon CS resmi VELOURA.
   - Foto produk asli VELOURA untuk menggantikan tautan gambar Unsplash.
4. **Kredensial Layanan Eksternal (jika fitur P3 ingin diaktifkan):** Akun/API key Google Cloud (OAuth), Meta Developer (Facebook), layanan OTP/SMTP email, serta akun sandbox Payment Gateway (Midtrans/Xendit).
