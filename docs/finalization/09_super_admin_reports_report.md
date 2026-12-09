# VELOURA FINALIZATION - PHASE 7: REAL SUPER ADMIN, DASHBOARD ANALYTICS, STORE MANAGEMENT & SALES REPORTS REPORT

Tanggal: 9 Desember 2026  
Workspace: `C:\xampp\htdocs\VELOURA`  
Branch: `phase-7-super-admin-reports` (dari checkpoint Phase 6 `2fcbfce`)  
Lingkungan: **Midtrans Core API Sandbox ONLY** + MariaDB Lokal (`127.0.0.1:3306`)

---

## 1. Kondisi Sebelum dan Sesudah Phase 7

- **Sebelum**:
  - `sa_store_admins_provider.dart` menyimpan daftar Admin Toko secara in-memory (dummy `@veloura.test`, tidak tersimpan ke MariaDB).
  - `sa_reports_page.dart` berupa `EmptyState` placeholder tanpa grafik, tanpa filter, dan tanpa ekspor CSV/PDF.
  - `sa_dashboard_page.dart` dan `admin_dashboard_page.dart` belum memiliki endpoint agregasi bisnis/operasional khusus (tidak menampilkan produk aktif/nonaktif/habis, varian stok rendah, jumlah pelanggan, atau log audit).
  - `SuperAdminShell` dan `AdminShell` masih me-mount seluruh 5 tab sekaligus lewat `IndexedStack`.
  - Pengaturan toko Click & Collect belum memiliki tabel persisten di database.
- **Sesudah**:
  - Seluruh modul Super Admin, Manajemen Admin Toko, Dashboard Operasional Admin, Dashboard Bisnis Super Admin, Laporan Penjualan, Grafik Tren, Produk Terlaris, Snapshot Inventori, Ekspor CSV & PDF, Pengaturan Toko, dan Log Audit Administratif terhubung 100% ke Laravel REST API & MariaDB.

---

## 2. Audit Mock Data yang Dihapus dari Mode Operasional

- `StoreAdminsNotifier` in-memory di `lib/features/super_admin/providers/sa_store_admins_provider.dart` digantikan penuh oleh `ApiStoreAdminRepository` + `storeAdminsListProvider`.
- Placeholder `EmptyState` di `lib/features/super_admin/sa_reports_page.dart` digantikan penuh oleh halaman laporan nyata (`ApiReportRepository`).
- Tidak ada angka omzet dummy, grafik acak, produk terlaris palsu, maupun alamat/jam toko karangan.

---

## 3. Database Backup & Migration (Non-Destruktif)

- Backup pra-migrasi terverifikasi: `database/backup_db_twinslady_dev_pre_phase7.sql` (`102.196 bytes`, gitignored, `-- Dump completed on 2026-12-09 18:16:15`).
- Migration non-destruktif baru:
  - `backend/database/migrations/2026_12_09_000008_add_phase7_store_settings_and_admin_audit_logs.php`
  - Dijalankan pada `db_veloura_test` dan `db_twinslady_dev`: **23/23 migrations `[Ran]`**.
- Perubahan skema:
  - `users`: menambahkan `must_change_password` (default `false`), `deactivated_at`, `deactivated_by`.
  - `store_settings`: tabel konfigurasi toko Click & Collect persisten (`store_name`, `pickup_address`, `contact_phone`, `contact_email`, `operating_hours`, `pickup_instructions`, `low_stock_threshold`, `updated_by`, timestamps).
  - `admin_audit_logs`: tabel audit aktivitas administratif tersanitasi (`actor_id`, `actor_role`, `action`, `target_type`, `target_id`, `summary`, `changes_json`, `ip_address`, `created_at`).

---

## 4. Role-Based Authorization

Status: **PASS**

- Middleware `['auth:sanctum', 'active', 'role:super_admin']` melindungi seluruh 15 endpoint `/api/v1/super-admin/*`.
- Admin Toko biasa dan Customer ditolak dengan HTTP `403` apabila mengakses manajemen admin, dashboard owner, laporan bisnis, ekspor CSV/PDF, pengaturan toko (`PUT`), atau audit log.
- Percobaan menyuntikkan role selain `admin` pada pembuatan/pembaruan Admin Toko ditolak eksplisit (`403 privilege_escalation_blocked`).
- Akun `super_admin` tidak dapat dimodifikasi atau dinonaktifkan melalui endpoint `/api/v1/super-admin/admins/*` (`404`).

---

## 5. Real Admin Account Management & Provisioning

Status: **PASS**

- Endpoint: `GET /admins`, `GET /admins/{id}`, `POST /admins`, `PATCH /admins/{id}`, `PATCH /admins/{id}/status`, `POST /admins/{id}/reset-password`.
- Role akun baru dipaksa menjadi `admin` oleh backend.
- Password wajib memenuhi kebijakan keamanan (`min:8`, huruf + angka, dikonfirmasi), disimpan via `Hash::make()`, tidak pernah dikembalikan dalam respons API, dan menandai `must_change_password = true`.
- Reset password sementara mencabut seluruh sesi lama dan menyatakan secara jujur bahwa pengiriman email SMTP belum dikonfigurasi.

---

## 6. Deaktivasi Akun & Session Revocation

Status: **PASS**

- Saat `PATCH /api/v1/super-admin/admins/{id}/status` dengan `is_active = false`:
  - `is_active` diubah ke `false`, `deactivated_at` & `deactivated_by` dicatat, `remember_token` dihapus.
  - Seluruh token Sanctum (`$admin->tokens()->delete()`) dan sesi aktif (driver `database` maupun `file`) langsung dicabut.
  - Login berikutnya ditolak (`403`), dan aktivasi kembali TIDAK memulihkan token/sesi lama yang telah dicabut.
  - Akun tidak dihapus secara fisik sehingga integritas riwayat inventori dan fulfillment tetap utuh.

---

## 7. Dashboard Admin Toko & Super Admin

Status: **PASS**

- **Admin Toko (`GET /api/v1/admin/dashboard`)**: agregasi langsung dari MariaDB (tidak bergantung halaman pagination) mencakup produk aktif, nonaktif, habis, varian stok rendah (`available_stock <= low_stock_threshold`), hitungan pesanan per status, pendapatan Production vs Sandbox terpisah, dan 10 aktivitas `stock_adjustments` terbaru.
- **Super Admin (`GET /api/v1/super-admin/dashboard`)**: memisahkan secara jelas `lifetime_metrics` (total Customer, Admin Toko aktif, produk aktif, total varian, transaksi butuh rekonsiliasi, transaksi legacy unverified) dan `period_metrics` (pesanan periode terpilih, selesai, gross sales environment terpilih, Sandbox sales total, Production verified revenue, pertumbuhan vs periode sebelumnya).

---

## 8. Definisi Metrik Bisnis, Aturan Pelaporan Keuangan & Isolasi Sandbox vs Production

Status: **PASS**

- Sumber kebenaran finansial: tabel `payments` dengan `attempt_status = 'settled'` dan `payment_status = 'paid'` (1 baris per settlement sah, bebas penghitungan ganda JOIN).
- `pending`, `cancelled`, `denied`, dan `expired` tidak pernah dihitung sebagai pendapatan.
- Transaksi `sandbox` dan `production` dipisahkan secara ketat di seluruh query, dashboard, grafik, tabel, CSV, dan PDF.
- Transaksi historis tanpa payment Midtrans terverifikasi diklasifikasikan sebagai `legacy_unverified_orders_count` dan TIDAK pernah dihitung sebagai pendapatan Production.
- Gross sales dicatat eksplisit bukan laba bersih (karena biaya operasional, MDR gateway, dan pajak tidak dihitung di sistem ini).
- Jika nilai periode sebelumnya Rp 0, `sales_growth_percent` bernilai `null` (tidak pernah `Infinity` atau persentase palsu).
- Seluruh periode bisnis menggunakan zona waktu **Asia/Jakarta (WIB)** yang dikonversi menjadi interval half-open UTC `[start_utc, end_utc)`.

---

## 9. Sales Analytics, Grafik, Produk Terlaris & Laporan Inventori

Status: **PASS**

- **Sales Analytics (`GET /super-admin/reports/sales`)**: mendukung `today`, `7d`, `month`, `year`, `custom` (maksimal 366 hari, validasi `end_date >= start_date`), pengelompokan `daily` / `weekly` / `monthly`, distribusi status pesanan, dan penjualan per kategori.
- **Produk Terlaris (`GET /super-admin/reports/best-selling-products`)**: murni dari `order_items` milik pembayaran settlement terverifikasi (memakai `product_name_snapshot` & `line_total`, tetap menghitung riwayat produk yang kini nonaktif, mengecualikan pending/cancelled/expired/keranjang/wishlist).
- **Laporan Inventori (`GET /super-admin/reports/inventory`)**: snapshot live `products` & `product_variants` dengan `available_stock = physical_stock - reserved_stock`, threshold stok rendah terkonfigurasi, read-only (tidak mengubah stok).

---

## 10. Ekspor Laporan CSV & PDF

Status: **PASS**

- Endpoint: `GET /api/v1/super-admin/reports/sales/export?format=csv|pdf` (khusus `super_admin`, rate-limited `throttle:20,1`, tidak mengandalkan satu halaman pagination, dan tercatat pada `admin_audit_logs`).
- **CSV**: menyertakan UTF-8 BOM untuk Microsoft Excel, header periode WIB & environment, serta proteksi **CSV Formula Injection** (menetralkan awalan `=`, `+`, `-`, `@`, `\t`, `\r` dengan tanda petik tunggal `'`).
- **PDF**: generator PDF 1.4 mandiri ber-branding VELOURA (tanpa arbitrary HTML, tanpa remote URL, dan tanpa menambah dependency Composer rentan), menampilkan periode WIB, environment `SANDBOX`/`PRODUCTION`, ringkasan Rupiah, dan pagination halaman.
- Flutter Web mengunduh file secara terautentikasi via `ApiClient.getBytes()` + `downloadReportFile()` (tanpa mengekspos URL publik).

---

## 11. Pengaturan Toko & Administrative Audit Log

Status: **PASS**

- `PUT /api/v1/super-admin/store-settings` menyimpan pengaturan toko ke `store_settings` dan otomatis terhubung ke `OrderReservationService::storeInfoPayload()` sehingga langsung tampil pada Customer Checkout & Tiket Pengambilan.
- `GET /api/v1/store/info` hanya mengekspos field publik (tanpa `low_stock_threshold` atau konfigurasi internal).
- `GET /api/v1/super-admin/audit-logs` menampilkan seluruh aktivitas administratif penting yang telah disanitasi (tanpa password, hash, token, secret, atau Pickup Code mentah).

---

## 12. Optimasi Performa & Integrasi Flutter

Status: **PASS**

- `SuperAdminShell` dan `AdminShell` kini menggunakan **lazy tab mounting** (`_visitedTabs = {0}`), selaras dengan `CustomerShell` dari Phase 6 Hotfix, sehingga tidak terjadi startup request storm saat login.
- Repository baru: `ApiStoreAdminRepository`, `ApiDashboardRepository`, `ApiReportRepository`, `ApiStoreSettingsRepository`.
- Seluruh tema pink-putih VELOURA, font Poppins, dan Floating Bottom Navigation Bar dipertahankan tanpa redesign.

---

## 13. Hasil Pengujian & Audit

| Pemeriksaan | Status | Hasil Aktual |
| :--- | :--- | :--- |
| `composer validate --strict` & `check-platform-reqs` | **PASS** | Valid, PHP 8.4.28 & seluruh ekstensi `success` |
| `composer audit` | **PASS** | `No security vulnerability advisories found.` |
| `php artisan migrate:status` | **PASS** | **23/23 migrations `[Ran]`** (`db_twinslady_dev` & `db_veloura_test`) |
| `php artisan route:list --path=api/v1` | **PASS** | **76 routes** aktif (17 route Phase 7 baru) |
| `php artisan test` (`db_veloura_test`) | **PASS** | **77 passed (801 assertions)**, 0 failed (`12.64s`) |
| `flutter analyze --no-pub` | **PASS** | `No issues found! (15.2s)` |
| `flutter test --reporter expanded` (Agent shell) | **BLOCKED** | Proxy loopback Agent (`WebSocketException HTTP 403`) |
| Uji Browser End-to-End Super Admin, CSV/PDF, Store Settings | **DEFERRED (Menunggu Uji Manual Pengguna)** | Lihat Bagian 15 |

---

## 14. Daftar File Baru & Diubah

### File Baru
- `backend/database/migrations/2026_12_09_000008_add_phase7_store_settings_and_admin_audit_logs.php`
- `backend/app/Models/StoreSetting.php`
- `backend/app/Models/AdminAuditLog.php`
- `backend/app/Services/Admin/AdminAuditService.php`
- `backend/app/Services/Store/StoreSettingsService.php`
- `backend/app/Services/Analytics/SalesAnalyticsService.php`
- `backend/app/Services/Analytics/ReportExportService.php`
- `backend/app/Http/Controllers/Api/V1/StoreAdminManagementController.php`
- `backend/app/Http/Controllers/Api/V1/AdminDashboardController.php`
- `backend/app/Http/Controllers/Api/V1/SuperAdminDashboardController.php`
- `backend/app/Http/Controllers/Api/V1/SuperAdminReportController.php`
- `backend/app/Http/Controllers/Api/V1/StoreSettingsController.php`
- `backend/tests/Feature/SuperAdminAndReportsPhase7Test.php`
- `lib/core/utils/file_downloader.dart`
- `lib/core/utils/file_downloader_stub.dart`
- `lib/core/utils/file_downloader_web.dart`
- `lib/data/repositories/api_store_admin_repository.dart`
- `lib/data/repositories/api_dashboard_repository.dart`
- `lib/data/repositories/api_report_repository.dart`
- `lib/data/repositories/api_store_settings_repository.dart`
- `docs/finalization/09_super_admin_reports_report.md`

### File Diubah
- `backend/app/Models/User.php`
- `backend/app/Services/Transaction/OrderReservationService.php`
- `backend/routes/api.php`
- `lib/core/network/api_client.dart`
- `lib/features/admin/admin_shell.dart`
- `lib/features/admin/admin_dashboard_page.dart`
- `lib/features/super_admin/super_admin_shell.dart`
- `lib/features/super_admin/providers/sa_store_admins_provider.dart`
- `lib/features/super_admin/sa_store_admins_page.dart`
- `lib/features/super_admin/sa_dashboard_page.dart`
- `lib/features/super_admin/sa_reports_page.dart`
- `lib/features/super_admin/sa_profile_page.dart`
- `test/sa_store_admins_test.dart`

---

## 15. Panduan Pengujian Manual Pengguna & Kesiapan Phase 8

1. **Refresh / Hot Restart** Flutter Web (`http://localhost:8080`).
2. Login sebagai **Super Admin** melalui portal Admin:
   - Periksa **Dashboard Super Admin** (verifikasi statistik MariaDB, toggle `Sandbox` vs `Production` -> Production tetap `Rp 0`).
   - Buka tab **Admin** -> buat satu akun Admin Toko pengujian (jangan nonaktifkan Admin utama Anda!) -> login di Incognito -> edit profil -> nonaktifkan -> pastikan sesi aktif tertolak & tidak bisa login -> aktifkan kembali.
   - Buka tab **Laporan** -> pilih `SANDBOX` -> pastikan transaksi Midtrans `VLR-20261209-000002` tampil pada ringkasan, grafik, produk terlaris, & tabel transaksi -> klik **Ekspor CSV** dan **Ekspor PDF** -> buka file hasil unduhan -> ganti ke `PRODUCTION` dan pastikan nilai tetap `Rp 0`.
   - Buka tab **Profil** -> buka **Pengaturan Toko (Click & Collect)** -> simpan alamat & jam operasional sah -> refresh browser -> cek **Log Audit Administratif** -> cek tampilan info toko di halaman Checkout / Tiket Pengambilan Customer.
3. Jalankan `flutter test --reporter expanded` melalui Windows PowerShell lokal.

- **Status Kesiapan Phase 8**: **READY AFTER MANUAL VERIFICATION**. Phase 7 berhenti di sini; Phase 8 tidak dimulai otomatis, Midtrans tetap Sandbox ONLY, dan tidak ada push otomatis ke GitHub.
