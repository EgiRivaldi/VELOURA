# VELOURA FINALIZATION - PHASE 6: REAL CLICK & COLLECT, PICKUP CODE & NOTIFICATION SYSTEM REPORT

Tanggal: 9 Desember 2026  
Workspace: `C:\xampp\htdocs\VELOURA`  
Branch: `phase-6-click-collect-notifications` (dari checkpoint Phase 5 `3fce618`)  
Lingkungan: **Midtrans Core API Sandbox ONLY** + MariaDB Lokal (`127.0.0.1:3306`)

---

## 1. Root Cause Tombol "Tandai Siap Diambil" Tidak Berfungsi

Audit source code aktual menemukan empat penyebab utama:

1. **Stub Phase 4 pada `lib/data/repositories/api_order_repository.dart`**:
   - `markOrderReadyForPickup()` melempar `ApiException(501, 'fulfillment_phase6', ...)`.
   - `validatePickupCode()` selalu mengembalikan `null`.
   - `confirmPickupHandover()` melempar `ApiException(501, 'fulfillment_phase6', ...)`.
2. **Endpoint fulfillment backend belum tersedia**:
   - `AdminOrderController` sebelumnya hanya menyediakan `index` dan `show` (read-only).
   - Belum ada endpoint `POST /api/v1/admin/orders/{id}/ready-for-pickup`, `POST /api/v1/admin/pickups/validate`, maupun `POST /api/v1/admin/pickups/complete`.
3. **Penanganan error senyap di `AdminOrderController` Flutter**:
   - `markOrderReadyForPickup()` menangkap exception dengan `catch (_) { return false; }` tanpa menyimpan `lastErrorMessage` atau menampilkan pesan error di UI.
4. **Sistem Notifikasi masih berbasis Mock**:
   - `notificationRepositoryProvider` masih terhubung ke `MockNotificationRepository` dan `userNotificationsProvider` langsung mengembalikan `[]` untuk seluruh akun backend (`user.isBackendSynced`).

---

## 2. Audit Pesanan Sandbox Existing pada Database Development

Inspeksi read-only `db_twinslady_dev` sebelum implementasi Phase 6:

- **`VLR-20261209-000002` (`id_order = 2`)**:
  - `order_status = dibayar`, `payment_status = paid`, `reservation_status = committed`.
  - `Payment #2`: `gateway_environment = sandbox`, `attempt_status = settled`, `gateway_status = settlement`, `reconciliation_status = none`, `inventory_committed_at = 2026-12-09T07:12:40+00:00`.
  - Varian `#32`: `stock = 9` (sudah berkurang 1 saat settlement), `reserved_stock = 1` (milik Order #1).
  - Kesimpulan: **100% terverifikasi settlement + inventory committed**, siap digunakan untuk pengujian end-to-end Click & Collect Sandbox.
- **`VLR-20261209-000001` (`id_order = 1`)**:
  - `order_status = menunggu_pembayaran`, `payment_status = pending`, `reservation_status = reserved`, `expired_at = 2026-12-09T07:15:56+00:00` (`14:15:56 WIB`), `inventory_committed_at = NULL`.
  - Reservasi TIDAK dilepaskan secara sepihak berdasarkan waktu lokal; rekonsiliasi status aktual dilakukan melalui `php artisan veloura:reconcile-payments` (Midtrans-aware).

---

## 3. Perubahan Database (Non-Destruktif) & Backup

- Backup pra-migrasi terverifikasi: `database/backup_db_twinslady_dev_pre_phase6.sql` (`96.790 bytes`, gitignored, `-- Dump completed on 2026-12-09 14:21:50`).
- Migration non-destruktif baru:
  - `backend/database/migrations/2026_12_09_000007_add_phase6_click_collect_pickup_and_notifications.php`
  - Dijalankan pada `db_veloura_test` dan `db_twinslady_dev`: **22/22 migrations `[Ran]`**.
- Perubahan skema:
  - Tabel `orders`: menambahkan `pickup_code_hash` (`varchar(64)`, unique), `pickup_code_encrypted` (`text`), `pickup_code_issued_at`, `pickup_code_redeemed_at`, `prepared_by_admin`, `handed_over_by_admin`.
  - Tabel baru `order_fulfillment_events`: audit trail permanen untuk aksi `ready_for_pickup`, `pickup_code_validated`, dan `pickup_completed`.
  - Tabel `notifications`: menambahkan kolom `read_at` (melengkapi `type`, `related_order_id`, `event_key` unique, `is_read`, `created_at` yang sudah ada).

---

## 4. REST API Fulfillment & Notifikasi (Total 59 Routes Aktif)

| Method | Endpoint | Proteksi | Fungsi |
| :--- | :--- | :--- | :--- |
| `POST` | `/api/v1/admin/orders/{id}/ready-for-pickup` | `auth:sanctum`, `active`, `role:admin,super_admin`, `throttle:30,1` | Menandai pesanan paid + inventory-committed menjadi `siap_diambil` & menerbitkan Pickup Code unik |
| `POST` | `/api/v1/admin/pickups/validate` | `auth:sanctum`, `active`, `role:admin,super_admin`, `throttle:10,1` | Memvalidasi Pickup Code (tanpa menyelesaikan pesanan) & mengembalikan info minimum + `confirmation_token` |
| `POST` | `/api/v1/admin/pickups/complete` | `auth:sanctum`, `active`, `role:admin,super_admin`, `throttle:15,1` | Menyelesaikan penyerahan barang secara atomik (`selesai`) + menandai kode telah digunakan |
| `GET` | `/api/v1/notifications` | `auth:sanctum`, `active` | Daftar notifikasi persisten milik akun terautentikasi + `unread_count` |
| `GET` | `/api/v1/notifications/unread-count` | `auth:sanctum`, `active` | Jumlah notifikasi belum dibaca milik akun terautentikasi |
| `PATCH` | `/api/v1/notifications/{id}/read` | `auth:sanctum`, `active` | Menandai satu notifikasi sudah dibaca (ownership check 403) |
| `POST` | `/api/v1/notifications/read-all` | `auth:sanctum`, `active` | Menandai seluruh notifikasi milik akun sudah dibaca |

---

## 5. Order State Machine & Perlindungan Stok

- Alur utama: `menunggu_pembayaran` -> `dibayar` / `diproses` -> `siap_diambil` -> `selesai`.
- Alur alternatif: `menunggu_pembayaran` -> `dibatalkan` / `kedaluwarsa`.
- `ClickCollectFulfillmentService` memisahkan `payment_status`, `order_status`, dan `reservation_status`:
  - `readyForPickup` menolak pesanan jika `order_status` bukan `dibayar`/`diproses`, `payment_status !== 'paid'`, `reservation_status !== 'committed'`, `attempt_status !== 'settled'`, `inventory_committed_at === null`, atau `reconciliation_status === 'required'`.
  - Endpoint fulfillment **tidak pernah** mengubah `payment_status` dan **tidak pernah** mengurangi `stock` atau `reserved_stock` lagi (inventory commit terjadi tepat 1x saat settlement Midtrans).

---

## 6. Keamanan Pickup Code

Diimplementasikan pada `backend/app/Services/Fulfillment/PickupCodeService.php`:

- Format kode baru: **`VLR-XXXXXX`** menggunakan CSPRNG `random_int()` dengan alfabet 32 karakter tanpa karakter ambigu (`32^6 > 1 miliar` kombinasi) dan collision retry.
- Mendukung kompatibilitas baca kode historis `TWL-XXXXXX` bila ada di data lama.
- Penyimpanan aman:
  - `pickup_code_hash`: HMAC-SHA256 (`hash_hmac('sha256', ...)`) dengan unique constraint di database.
  - `pickup_code_encrypted`: `Crypt::encryptString()` sehingga hanya didekripsi oleh `OrderResource` untuk **Customer pemilik pesanan** saat status `siap_diambil` dan belum digunakan (`pickup_code_redeemed_at === null`).
- Tidak pernah mencetak kode mentah ke log atau mengirim kode mentah di dalam pesan notifikasi.
- Endpoint `POST /api/v1/admin/pickups/validate` dilindungi rate limiting (`throttle:10,1`).

---

## 7. Validasi Kode & Atomic Order Completion

- **Tahap 1 (Validasi)**: `POST /api/v1/admin/pickups/validate` memverifikasi format, hash kode, status `siap_diambil`, pembayaran sah, dan belum pernah digunakan, lalu menerbitkan `confirmation_token` berumur 10 menit (terikat ke `id_order`, `code_hash`, dan `admin_id`). Validasi saja TIDAK mengubah status pesanan.
- **Tahap 2 (Konfirmasi Atomik)**: `POST /api/v1/admin/pickups/complete` mengunci baris `orders` (`lockForUpdate()`), memverifikasi ulang `confirmation_token` dan kecocokan kode terhadap `id_order`, menandai `pickup_code_redeemed_at` + `picked_up_at` + `handed_over_by_admin`, mengubah status menjadi `selesai`, dan mencatat `order_fulfillment_events`.
- Penggunaan ulang kode atau permintaan bersamaan oleh dua Admin ditolak dengan HTTP `409 pickup_code_already_used`.

---

## 8. Integrasi Flutter (Admin, Customer Pickup, Notifikasi)

- **`ApiOrderRepository`**: Terhubung nyata ke `/admin/orders/{id}/ready-for-pickup`, `/admin/pickups/validate`, dan `/admin/pickups/complete`.
- **`ApiNotificationRepository` & `notification_provider.dart`**: Menggantikan `MockNotificationRepository` dalam mode operasional untuk Customer, Admin Toko, dan Super Admin tanpa fallback mock.
- **`AdminOrdersPage` & `AdminDashboardPage`**:
  - Placeholder kode diubah dari `TWL-7K4P9Q` menjadi **`VLR-7K4P9Q`**.
  - Tab `Verifikasi Bayar` diganti menjadi **`Menunggu Pembayaran`**; seluruh dialog/tombol verifikasi pembayaran manual palsu telah dihapus.
  - Tombol **"Tandai Siap Diambil"** aktif dengan indikator loading, SnackBar sukses/error jujur, dan refresh otomatis seluruh provider terkait.
  - Form **"Validasi Kode Pengambilan"** membuka sheet konfirmasi minimum (Invoice, Nama Customer, Item + Qty, Status Pembayaran, badge `SANDBOX`) sebelum Admin menekan **"Konfirmasi Penyerahan Barang (Selesai)"**.
- **`CustomerPickupCodeScreen`**:
  - Menampilkan Pickup Code `VLR-XXXXXX` dari backend + tombol Salin Kode saat `siap_diambil`.
  - Menampilkan pesan jelas **"Kode Pengambilan Telah Digunakan"** saat pesanan sudah `selesai`.
  - Menghapus fallback `TWL-XXXXXX` dan jam operasional hardcoded palsu; menggunakan `order.storeLocation` dari konfigurasi backend.

---

## 9. Sistem Notifikasi Nyata (In-App REST API)

- `NotificationService` terhubung pada seluruh event siklus pesanan & pembayaran:
  - Customer: `order_created`, `payment_verified`, `order_ready`, `order_completed`, `order_cancelled`, `order_expired`.
  - Admin Toko & Super Admin: `order_need_prep` (saat settlement terverifikasi) dan `payment_reconciliation` (saat terjadi anomali rekonsiliasi).
- Deduplikasi dijamin melalui unique constraint `notifications.event_key`.
- Notifikasi bersifat in-app berbasis REST API + refresh (tidak mengklaim FCM push notification real-time).

---

## 10. Hasil Pengujian & Audit

| Pemeriksaan | Status | Hasil Aktual |
| :--- | :--- | :--- |
| `composer validate --strict` | **PASS** | `./composer.json is valid` |
| `composer check-platform-reqs` | **PASS** | PHP 8.4.28 & semua ekstensi `success` |
| `composer audit` | **PASS** | `No security vulnerability advisories found.` |
| `php artisan migrate:status` | **PASS** | 22/22 migrations `[Ran]` (`db_twinslady_dev` & `db_veloura_test`) |
| `php artisan route:list --path=api/v1` | **PASS** | **59 routes** aktif (7 route Phase 6 baru) |
| `php artisan test` (isolated `db_veloura_test`) | **PASS** | **73 passed (720 assertions)**, 0 failed (`11.11s`) |
| `flutter analyze --no-pub` | **PASS** | `No issues found! (ran in 16.3s)` |
| `flutter test --no-pub --reporter expanded` (Agent shell) | **BLOCKED** | Proxy loopback Agent (`WebSocketException HTTP 403`) |
| Uji End-to-End Browser pada `VLR-20261209-000002` | **DEFERRED (Menunggu Uji Manual Pengguna)** | Lihat Bagian 12 |

---

## 11. Daftar File Baru & Diubah

### File Baru
- `backend/database/migrations/2026_12_09_000007_add_phase6_click_collect_pickup_and_notifications.php`
- `backend/app/Models/OrderFulfillmentEvent.php`
- `backend/app/Services/Fulfillment/PickupCodeService.php`
- `backend/app/Services/Fulfillment/ClickCollectFulfillmentService.php`
- `backend/app/Services/Notification/NotificationService.php`
- `backend/app/Http/Controllers/Api/V1/AdminPickupController.php`
- `backend/app/Http/Controllers/Api/V1/NotificationController.php`
- `backend/app/Http/Resources/Api/V1/NotificationResource.php`
- `backend/tests/Feature/ClickCollectAndNotificationsPhase6Test.php`
- `lib/data/repositories/api_notification_repository.dart`
- `docs/finalization/08_click_collect_notifications_report.md`

### File Diubah
- `backend/app/Models/Order.php`
- `backend/app/Models/Notification.php`
- `backend/app/Http/Controllers/Api/V1/AdminOrderController.php`
- `backend/app/Http/Resources/Api/V1/OrderResource.php`
- `backend/app/Services/Transaction/OrderReservationService.php`
- `backend/app/Services/Payment/PaymentService.php`
- `backend/routes/api.php`
- `lib/data/models/order_model.dart`
- `lib/data/repositories/api_order_repository.dart`
- `lib/features/notifications/providers/notification_provider.dart`
- `lib/features/admin/providers/admin_order_provider.dart`
- `lib/features/admin/admin_dashboard_page.dart`
- `lib/features/admin/admin_orders_page.dart`
- `lib/features/customer/customer_pickup_code_screen.dart`
- `lib/features/customer/customer_order_detail_screen.dart`

---

## 12. Panduan Pengujian Manual End-to-End (Untuk Pengguna)

1. Pastikan backend Laravel pada `localhost:8000` berjalan dan jalankan `php artisan config:clear` bila diperlukan.
2. (Opsional) Untuk merekonsiliasi pesanan lama `VLR-20261209-000001` secara Midtrans-aware, jalankan di Windows PowerShell lokal:
   ```powershell
   $env:Path = "C:\tools\php84;C:\ProgramData\ComposerSetup\bin;$env:Path"
   Set-Location C:\xampp\htdocs\VELOURA\backend
   php artisan veloura:reconcile-payments
   ```
3. **Refresh / Hot Restart** Flutter Web (`http://localhost:8080`).
4. Login sebagai **Admin Toko** -> buka **Kelola Pesanan Toko** -> temukan pesanan **`VLR-20261209-000002`** (`PAID`, `SANDBOX`, `Diproses`).
5. Klik **"Tandai Siap Diambil"** -> pastikan status berubah menjadi **Siap Diambil**.
6. Buka sesi browser berbeda (mis. Incognito), login sebagai **Customer** pemilik `VLR-20261209-000002`:
   - Cek halaman **Notifikasi** -> pastikan notifikasi **"Pesanan Siap Diambil di Toko"** muncul (tanpa kode mentah di teks notifikasi).
   - Buka **Detail Pesanan** -> klik **"Buka Tiket Pengambilan (Pickup Code)"** -> salin kode `VLR-XXXXXX`.
7. Kembali ke sesi **Admin Toko**:
   - Masukkan kode `VLR-XXXXXX` pada kolom **Validasi Kode Pengambilan** -> klik **Validasi**.
   - Periksa ringkasan pesanan di bottom sheet -> klik **"Konfirmasi Penyerahan Barang (Selesai)"**.
   - Pastikan status berubah menjadi **Selesai**.
8. Coba validasi ulang kode `VLR-XXXXXX` yang sama -> pastikan ditolak dengan pesan kode sudah pernah digunakan.
9. Kembali ke sesi **Customer** -> cek notifikasi **"Pesanan Selesai Diambil"** dan pastikan halaman Pickup Code menampilkan **"Kode Pengambilan Telah Digunakan"**.
10. Jalankan juga `flutter test --reporter expanded` melalui Windows PowerShell lokal.

---

## 13. Kendala yang Tersisa & Status Kesiapan Phase 7

- `flutter test` masih `BLOCKED` di terminal Agent karena proxy loopback `HTTP 403` (verifikasi lokal via Windows PowerShell).
- Informasi alamat & jam operasional toko masih menunggu konfigurasi env `VELOURA_STORE_*` dari pengguna bila ingin menampilkan alamat/jam resmi toko (saat ini jujur menampilkan status belum dikonfigurasi).
- **Status Kesiapan Phase 7**: **READY AFTER MANUAL E2E VERIFICATION**. Phase 6 berhenti di sini; Phase 7 tidak dijalankan otomatis, Midtrans tetap Sandbox ONLY, dan tidak ada push otomatis ke GitHub.
