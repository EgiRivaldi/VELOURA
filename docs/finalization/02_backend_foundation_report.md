# VELOURA FINALIZATION: PHASE 1 REPORT (BACKEND FOUNDATION & DATABASE READINESS)

**Proyek:** VELOURA (E-Commerce Fashion Click & Collect)  
**Workspace:** `c:\xampp\htdocs\VELOURA`  
**Branch Pengembangan Lokal:** `phase-1-backend-foundation` (dari `main` @ `d74c61c`)  
**Tanggal Pelaksanaan:** 9 Desember 2026  
**Status Keseluruhan Phase 1:** **PARTIAL** (Fondasi database, migration baseline, test isolation, backend security hardening, dan live API readiness **PASS**; upgrade PHP 8.3+/Laravel 13 **BLOCKED** oleh PHP 8.0.30 lokal; `flutter test` **BLOCKED** di terminal sesi ini oleh `http_proxy` lokal pada loopback WebSocket)

---

## Ringkasan Status per Area

| Area Evaluasi | Status | Keterangan Singkat |
| :--- | :---: | :--- |
| Task 1: Backup & Git Safety | **PASS** | Branch lokal `phase-1-backend-foundation` dibuat; backup terverifikasi `db_twinslady_dev` (`54,572 bytes`); tidak ada `.env`, `.env.testing`, atau `*.sql` masuk git. |
| Task 2: Environment Audit & PHP/Laravel Upgrade | **BLOCKED** (Upgrade) / **PASS** (Audit) | PHP lokal hanya `8.0.30` (EOL) di `C:\xampp\php\php.exe`. Upgrade ke Laravel 13 (memerlukan PHP `>= 8.3`) ditahan tanpa `--ignore-platform-reqs`. |
| Task 3: Database Safety & Baseline Migrations | **PASS** | 16 migration berjalan bersih pada database kosong `db_veloura_test` dan non-destruktif pada `db_twinslady_dev` (data lama 100% utuh). |
| Task 4: Isolated Test Environment & Backend Tests | **PASS** | `db_veloura_test` terisolasi penuh; `phpunit.xml`, `.env.testing`, guard `TestCase.php`, dan `18/18` PHPUnit tests lulus (`1.20s`). |
| Task 5: Backend Security Hardening | **PARTIAL** | Composer audit blocking diaktifkan kembali, CORS diperketat, Sanctum expiration aktif, rate limiter diperbaiki, pagination tervalidasi, produk/varian nonaktif tertutup di endpoint publik. Sisa risiko: 46 CVE Laravel 9/Symfony menunggu upgrade PHP 8.3+. |
| Task 6: Local Backend Readiness & Health Check | **PASS** | Laravel berjalan di `http://127.0.0.1:8000`, `/api/v1/health` non-sensitif (`HTTP 200`), endpoint katalog & auth terverifikasi, `lib/core/config/api_config.dart` siap tanpa hardcode IP. |
| Task 7: Preserve Frontend (`flutter analyze` / `flutter test`) | **PARTIAL** | Frontend existing dan 7 Mock Repository dipertahankan 100%. `flutter analyze` **PASS** (`No issues found!`); `flutter test` **BLOCKED** oleh proxy terminal lokal (`HTTP 403` pada loopback WebSocket `127.0.0.1`). |

---

## 1. Kondisi Sebelum Perbaikan

1. **Git & Workspace:** Branch `main` berada di commit `d74c61c` dalam kondisi bersih tanpa branch pengembangan terpisah untuk finalisasi backend.
2. **Runtime Backend:** Hanya tersedia `C:\xampp\php\php.exe` (PHP `8.0.30`, EOL), Composer `2.11.2`, dan Laravel `9.52.23` (EOL). PHP, Composer, dan MySQL belum terdaftar pada `PATH`.
3. **Database MariaDB:** Layanan `mysqld.exe` (`10.4.32-MariaDB`) tidak berjalan di port `3306`, dan opsi `bind-address="127.0.0.1"` di `C:\xampp\mysql\bin\my.ini` masih dikomentari.
4. **Ketidaklengkapan Migration:**
   - `2014_10_12_000000_create_users_table.php` masih menggunakan skema default Laravel (`id`, `name`, `timestamps`) yang tidak kompatibel dengan tabel aktual `users` (`id_user` signed `int(11)`, `full_name`, `role`, `auth_provider`, `provider_uid`, `created_by`).
   - 8 tabel inti (`categories`, `products`, `carts`, `orders`, `order_items`, `payment_methods`, `payments`, `notifications`) tidak memiliki file migration `create_*`, sehingga migrasi dari database kosong akan gagal.
5. **Isolasi Testing & Dev Dependencies:** `backend/phpunit.xml` mengomentari konfigurasi DB testing, tidak ada `.env.testing`, `backend/vendor/` sebelumnya diinstal tanpa `require-dev` (`phpunit` dan `collision` tidak ada), dan command `php artisan test:api` belum memblokir eksekusi pada database development.
6. **Celah Keamanan & Kualitas API:**
   - `backend/composer.json` menonaktifkan security audit blocking (`audit.block: false`, `policy.advisories.block: false`).
   - `backend/config/cors.php` membuka `allowed_origins => ['*']`.
   - `backend/config/sanctum.php` menyetel `expiration => null` (token tidak pernah kedaluwarsa).
   - `RouteServiceProvider` memakai `$request->user()?->id` padahal primary key `User` adalah `id_user`, serta belum memiliki rate limiter khusus endpoint auth.
   - `ProductController::index()` belum memvalidasi batas `per_page`, `ProductController::show()` mengekspos produk nonaktif (`is_available = false`) beserta varian nonaktif (`is_active = false`), dan `Product::getTotalAvailableStockAttribute()` hanya memeriksa relasi `variants` bukan `activeVariants`.
   - `Authenticate::redirectTo()` mengarahkan request API tanpa header `Accept: application/json` ke `route('login')` yang tidak ada.
   - Belum ada endpoint health check non-sensitif.

---

## 2. Versi PHP dan Laravel Aktual

| Komponen | Lokasi / Detail | Versi Aktual | Status Dukungan |
| :--- | :--- | :--- | :--- |
| PHP CLI | `C:\xampp\php\php.exe` (tidak di `PATH`) | `8.0.30 (cli) ZTS x64` | EOL (tidak menerima security patch) |
| PHP Extensions | `pdo_mysql`, `pdo_sqlite`, `mysqli`, `openssl`, `mbstring`, `curl`, `fileinfo`, `zip`, `bcmath`, `json`, `tokenizer`, `xml` | Terpasang & aktif | Memenuhi syarat Laravel 9 |
| Composer | `C:\xampp\php\composer.phar` | `2.11.2` | Aktif |
| Laravel Framework | `backend/` | `9.52.23` | EOL |
| MariaDB Server | `C:\xampp\mysql\bin\mysqld.exe` | `10.4.32-MariaDB` | Berjalan lokal di `127.0.0.1:3306` |

---

## 3. Hasil Audit Dependency

Pemeriksaan `composer audit` pada `backend/` menemukan **46 security vulnerability advisories pada 7 package** serta **1 package abandoned**:

| Package | Jumlah Advisory | Catatan Utama |
| :--- | :---: | :--- |
| `laravel/framework` | 29 | Termasuk kerentanan High/Critical pada versi `< 12.74.0` / `< 13.44.1` (auth guard, validation, signed URL, Blade). |
| `symfony/http-foundation` | 6 | Kerentanan versi Symfony 6.0.x yang terkunci oleh Laravel 9 / PHP 8.0. |
| `symfony/routing` | 5 | Kerentanan URL generator / host placeholder pada Symfony 6.0.x. |
| `symfony/mime` | 2 | Header/SMTP injection pada Symfony 6.0.x. |
| `symfony/http-kernel` | 2 | Kerentanan HTTP kernel pada Symfony 6.0.x. |
| `symfony/mailer` | 1 | Kerentanan mailer pada Symfony 6.0.x. |
| `symfony/process` | 1 | `CVE-2024-51736` (Windows command execution hijack). |
| `fruitcake/laravel-cors` | Abandoned | Sudah tidak dipelihara; pada Laravel 10/11/12/13 digantikan oleh CORS bawaan `Illuminate\Http\Middleware\HandleCors`. |

Perubahan kebijakan audit yang telah diterapkan di `backend/composer.json`:
- `config.audit.block` diubah dari `false` menjadi **`true`**.
- `config.policy.advisories.block` diubah dari `false` menjadi **`true`**.
- Terverifikasi melalui `composer config --list`: `[audit.abandoned] fail`, `[audit.block] true`, `[policy.advisories.block] true`.

---

## 4. Status Upgrade PHP & Laravel

- **Status:** **BLOCKED** (memerlukan instalasi manual PHP CLI modern di sistem pengguna).
- **Alasan Teknis:**
  - Sistem hanya memiliki PHP `8.0.30` di `C:\xampp\php\php.exe`.
  - **Laravel 13** memerlukan **PHP `>= 8.3`** (dan **Laravel 11/12** memerlukan **PHP `>= 8.2`**).
  - Sesuai aturan keamanan Phase 1, upgrade **tidak dipaksa** dengan `--ignore-platform-reqs` dan pemeriksaan `composer audit` **tidak dinonaktifkan**.
- **Rekomendasi Tanpa Menghapus XAMPP:**
  - Pasang **PHP 8.3 atau 8.4 NTS/ZTS (x64)** secara terpisah di folder tersendiri (misalnya `C:\tools\php84`) hanya untuk menjalankan CLI (`php artisan`, `composer`), sementara MariaDB dan phpMyAdmin XAMPP tetap berjalan tanpa terganggu.

---

## 5. Status Koneksi MariaDB

- **Status:** **PASS**
- MariaDB dijalankan lokal dengan pengikatan ketat ke loopback (`--bind-address=127.0.0.1 --standalone`) pada port `3306`.
- Koneksi `PDO` / `mysql` dari Laravel ke `127.0.0.1:3306` terverifikasi aktif baik melalui PHPUnit (`db_veloura_test`) maupun live HTTP `/api/v1/health` (`db_twinslady_dev`).
- **Catatan Keamanan:** Di `C:\xampp\mysql\bin\my.ini` baris 46, `# bind-address="127.0.0.1"` masih berstatus komentar. Disarankan mengaktifkan baris tersebut agar MariaDB tidak pernah listen di semua interface saat dinyalakan melalui XAMPP Control Panel.

---

## 6. Nama Database Development dan Testing (Tanpa Password)

| Lingkungan | Nama Database | Host & Port | Keterangan |
| :--- | :--- | :--- | :--- |
| Database Legacy Backup | `db_twinslady` | `127.0.0.1:3306` | 9 tabel asli (kosong, tanpa tabel `migrations`). Tidak dimodifikasi. |
| Database Development Aktif | `db_twinslady_dev` | `127.0.0.1:3306` | 14 tabel lengkap + data seed (7 users, 4 categories, 8 products, 29 variants, 3 payment_methods, 16 migrations). Backup terverifikasi tersimpan di `database/backup_db_twinslady_dev_pre_phase1.sql` (`54,572 bytes`, gitignored). |
| Database Testing Terisolasi | `db_veloura_test` | `127.0.0.1:3306` | Database baru khusus PHPUnit (`phpunit.xml` + `backend/.env.testing`). Terproteksi guard `TestCase.php` agar test tidak pernah menyentuh `db_twinslady` / `db_twinslady_dev`. |

*(Kredensial dan password tidak dicantumkan demi keamanan.)*

---

## 7. Hasil Audit Schema

Audit read-only terhadap `information_schema` pada `db_twinslady_dev` dan perbandingan dengan `database/backup_db_twinslady.sql` serta `docs/tahap4a/02_database_final_design.md` menunjukkan:

1. **Keberadaan 10 Tabel Domain:** Seluruh 10 tabel (`users`, `categories`, `products`, `product_variants`, `carts`, `orders`, `order_items`, `payment_methods`, `payments`, `notifications`) plus 4 tabel Laravel (`migrations`, `password_resets`, `failed_jobs`, `personal_access_tokens`) tersedia dengan engine `InnoDB`.
2. **Tipe Primary Key & Foreign Key (Signed vs Unsigned):**
   - 9 tabel legacy memakai primary key **signed `int(11) AUTO_INCREMENT`** (`id_user`, `id_category`, `id_product`, `id_cart`, `id_order`, `id_order_item`, `id_payment_method`, `id_payment`, `id_notification`).
   - `product_variants.id_variant` memakai **unsigned `int(10) unsigned AUTO_INCREMENT`**, selaras dengan kolom FK `carts.id_variant` dan `order_items.id_variant` (`int(10) unsigned NULL`).
   - `product_variants.id_product` memakai **signed `int(11)`**, selaras dengan `products.id_product`.
   - Seluruh **15 Foreign Key** pada `db_twinslady_dev` dan hasil migrasi baru `db_veloura_test` identik 100%.
3. **Unique Constraints & Status:**
   - `users`: unique pada `provider_uid`, `username`, `email`, `phone_number`.
   - `orders`: unique pada `invoice_number`, `pickup_code`; default `order_status = 'Menunggu Pembayaran'`.
   - `payments`: unique pada `idempotency_key`; default `payment_status = 'Unpaid'`.
   - `notifications`: unique pada `event_key`.
   - `product_variants`: unique pada `sku` (`uk_sku`) dan komposit `(id_product, size, color)` (`uk_product_size_color`).
4. **Catatan Data `payment_methods` di `db_twinslady_dev`:** Saat ini masih terdapat 3 metode pembayaran berstatus `is_active = 1` (`QRIS Instant`, `DANA E-Wallet`, `BCA Virtual Account`). Sesuai keputusan bisnis QRIS-only (dan menjaga data historis), penonaktifan metode non-QRIS melalui flag `is_active = 0` di backend/DB akan diselaraskan pada fase implementasi transaksi tanpa menghapus baris data.

---

## 8. Migration yang Dibuat atau Diperbaiki

Semua migration bersifat **non-destruktif** dan **idempoten** (memeriksa `Schema::hasTable` / keberadaan indeks sebelum membuat objek):

| File Migration | Tindakan | Hasil Uji |
| :--- | :--- | :--- |
| `2014_10_12_000000_create_users_table.php` | Diperbaiki agar selaras dengan skema VELOURA (`id_user`, `auth_provider`, `provider_uid`, `full_name`, `role`, `created_by`, dll.) | **PASS** (fresh `db_veloura_test` & aman pada DB existing) |
| `2026_11_10_000001_create_categories_table.php` | Baru (baseline `categories`) | **PASS** |
| `2026_11_10_000002_create_products_table.php` | Baru (baseline `products` + FK `products_ibfk_1`) | **PASS** |
| `2026_11_10_000003_create_carts_table.php` | Baru (baseline `carts` + FK `carts_ibfk_1`, `carts_ibfk_2`) | **PASS** |
| `2026_11_10_000004_create_orders_table.php` | Baru (baseline `orders` + FK `orders_ibfk_1`, `orders_ibfk_2`) | **PASS** |
| `2026_11_10_000005_create_order_items_table.php` | Baru (baseline `order_items` + FK `order_items_ibfk_1`, `order_items_ibfk_2`) | **PASS** |
| `2026_11_10_000006_create_payment_methods_table.php` | Baru (baseline `payment_methods`) | **PASS** |
| `2026_11_10_000007_create_payments_table.php` | Baru (baseline `payments` + FK `payments_ibfk_1`, `payments_ibfk_2`) | **PASS** |
| `2026_11_10_000008_create_notifications_table.php` | Baru (baseline `notifications` + FK `notifications_ibfk_1`) | **PASS** |
| `2026_12_09_000001_add_operational_indexes_to_orders_payments_notifications.php` | Baru (menambahkan indeks `idx_orders_status`, `idx_payments_status`, `idx_notifications_user_read` jika belum ada) | **PASS** (terpasang pada `db_veloura_test` dan `db_twinslady_dev` tanpa kehilangan data) |

Verifikasi non-destruktif pada `db_twinslady_dev` setelah `php artisan migrate`:
- `users`: 7 baris (utuh)
- `categories`: 4 baris (utuh)
- `products`: 8 baris (utuh)
- `product_variants`: 29 baris (utuh)
- `payment_methods`: 3 baris (utuh)
- `personal_access_tokens`: 10 baris (utuh)
- `migrations`: 16 baris tercatat

---

## 9. Endpoint yang Berhasil Diuji

### A. Pengujian Live HTTP (`http://127.0.0.1:8000` -> `db_twinslady_dev`)

| Method & Endpoint | Status HTTP | Hasil |
| :--- | :---: | :--- |
| `GET /api/v1/health` | `200 OK` | **PASS** (`{"success":true,"status":"ok","service":"veloura-api","database":"connected",...}` tanpa data sensitif) |
| `GET /api/v1/categories` | `200 OK` | **PASS** (mengembalikan 4 kategori aktif) |
| `GET /api/v1/products?per_page=2` | `200 OK` | **PASS** (mengembalikan katalog produk terpaginasi) |
| `GET /api/v1/products?per_page=100` | `422 Unprocessable Entity` | **PASS** (validasi batas maksimal `per_page <= 50` bekerja) |
| `GET /api/v1/auth/me` (tanpa token) | `401 Unauthorized` | **PASS** (JSON terstruktur tanpa redirect error) |

### B. Pengujian Terisolasi via PHPUnit (`db_veloura_test`)

| Endpoint / Fitur | Status | Cakupan Pengujian |
| :--- | :---: | :--- |
| `GET /api/v1/health` & CORS | **PASS** | Respons non-sensitif, origin `http://localhost:8080` diizinkan, origin tidak dikenal ditolak header CORS-nya. |
| `POST /api/v1/auth/register` | **PASS** | Membuat customer baru, hash Bcrypt, menerbitkan token Sanctum, menolak eskalasi `role=super_admin`. |
| `POST /api/v1/auth/login` | **PASS** | Login valid (`200`), password salah (`401`), akun passwordless Google (`401` tanpa error 500). |
| `GET /api/v1/auth/me` & `POST /api/v1/auth/logout` | **PASS** | Akses profil valid dengan Bearer token (`200`), tanpa token/header JSON (`401`), logout mencabut token di `personal_access_tokens`. |
| `GET /api/v1/admin/ping` & `/api/v1/super-admin/ping` | **PASS** | Guest (`401`), Customer (`403`), Admin (`200` admin / `403` super-admin), Super Admin (`200` keduanya). |
| `GET /api/v1/categories` & `/api/v1/categories/{id}` | **PASS** | Menghitung hanya produk aktif (`is_available = true`), ID non-numerik -> `404`. |
| `GET /api/v1/products` & `/api/v1/products/{id}` | **PASS** | Hanya produk & varian aktif, perhitungan `available_stock = stock - reserved_stock` akurat, produk nonaktif -> `404`, parameter pagination & `sort_by` tidak valid -> `422`. |

### C. Panduan Konfigurasi API Base URL (Laptop & HP via LAN)

Flutter tidak lagi memerlukan hardcode IP LAN. Gunakan `ApiConfig` di `lib/core/config/api_config.dart` dengan `--dart-define`:

- **Flutter Web di laptop (default):**
  ```powershell
  flutter run -d web-server --web-port=8080 --dart-define=VELOURA_API_BASE_URL=http://127.0.0.1:8000/api/v1
  ```
- **Android Emulator:**
  ```powershell
  flutter run --dart-define=VELOURA_API_BASE_URL=http://10.0.2.2:8000/api/v1
  ```
- **HP fisik pada Wi-Fi lokal (LAN):**
  1. Jalankan Laravel pada interface LAN (hanya di jaringan Wi-Fi lokal terpercaya, **jangan port-forward ke internet publik**):
     ```powershell
     C:\xampp\php\php.exe artisan serve --host=0.0.0.0 --port=8000
     ```
  2. Cek IPv4 lokal laptop (`ipconfig`), lalu jalankan Flutter:
     ```powershell
     flutter run --dart-define=VELOURA_API_BASE_URL=http://<IP_LAN_LAPTOP>:8000/api/v1
     ```
  3. Jika mengakses Flutter Web dari perangkat lain di LAN, tambahkan origin tersebut ke `CORS_ALLOWED_ORIGINS` di `backend/.env`.

---

## 10. Hasil Pengujian Backend

- **Perintah:** `C:\xampp\php\php.exe artisan test` (pada `backend/`)
- **Target Database:** `db_veloura_test` (menggunakan `DatabaseTransactions` InnoDB, rollback otomatis)
- **Status:** **PASS (`18 passed`, `0 failed`, `1.20s`)**
- **Rincian Suite:**
  - `Tests\Unit\ExampleTest` (1 passed)
  - `Tests\Feature\ExampleTest` (1 passed)
  - `Tests\Feature\DatabaseSchemaCompatibilityTest` (3 passed)
  - `Tests\Feature\HealthAndSecurityTest` (3 passed)
  - `Tests\Feature\AuthAndRoleAuthorizationTest` (7 passed)
  - `Tests\Feature\CatalogEndpointsTest` (3 passed)

---

## 11. Hasil Flutter Analyze

- **Perintah:** `flutter analyze`
- **Status:** **PASS**
- **Output:** `No issues found! (ran in 178.9s)` (`exit code 0`)

---

## 12. Hasil Flutter Test

- **Perintah:** `flutter test --reporter expanded` dan verifikasi ulang `flutter test test/widget_test.dart --no-pub`
- **Status:** **BLOCKED** (lingkungan terminal sesi ini)
- **Penyebab Terverifikasi:** Lingkungan eksekusi memiliki variabel `http_proxy=http://127.0.0.1:61908` dan `https_proxy=http://127.0.0.1:61908` tanpa pengecualian `NO_PROXY` untuk loopback. Akibatnya koneksi WebSocket lokal `flutter_tester` ke `http://127.0.0.1:<random_port>` ditolak proxy dengan error:
  `WebSocketException: Connection to 'http://127.0.0.1:<port>#' was not upgraded to websocket, HTTP status code: 403`.
- Sesuai aturan keamanan, proxy tidak di-bypass. Perubahan Flutter pada Phase 1 hanya menambahkan 1 file konstanta independen (`lib/core/config/api_config.dart`) yang sudah lulus `flutter analyze` tanpa menyentuh satu pun file UI/repository/test existing. Pengguna perlu menjalankan `flutter test --reporter expanded` langsung di PowerShell lokal (di luar proxy tersebut) untuk konfirmasi penuh.

---

## 13. Daftar File yang Diubah dan Dibuat

### File Diubah
1. `backend/composer.json` (mengaktifkan `audit.block: true` & `policy.advisories.block: true`)
2. `backend/.gitignore` (menambahkan `.env.testing`)
3. `backend/.env.example` (menambahkan konfigurasi non-rahasia `SANCTUM_TOKEN_EXPIRATION` dan `CORS_ALLOWED_ORIGINS`)
4. `backend/phpunit.xml` (memaksa koneksi `mysql` ke `db_veloura_test` dan `APP_DEBUG=false`)
5. `backend/config/cors.php` (mengganti wildcard `*` dengan allowlist origin berbasis env)
6. `backend/config/sanctum.php` (mengaktifkan masa berlaku token `SANCTUM_TOKEN_EXPIRATION`, default 1440 menit)
7. `backend/app/Providers/RouteServiceProvider.php` (perbaikan `getKey()` untuk `id_user` + rate limiter `auth`)
8. `backend/app/Http/Middleware/Authenticate.php` (mencegah redirect ke `route('login')` untuk `/api/*`)
9. `backend/app/Exceptions/Handler.php` (respons JSON terstruktur untuk 401/404/405/429 pada `/api/*`)
10. `backend/app/Http/Controllers/Api/V1/AuthController.php` (normalisasi email, guard password null untuk akun Google, safe logout)
11. `backend/app/Http/Controllers/Api/V1/CategoryController.php` (validasi ID numerik, hitung hanya produk aktif)
12. `backend/app/Http/Controllers/Api/V1/ProductController.php` (validasi pagination & `sort_by`, blokir produk/varian nonaktif pada `show`)
13. `backend/app/Models/Product.php` (perbaikan kalkulasi `total_available_stock` saat `activeVariants` di-eager-load)
14. `backend/routes/api.php` (penambahan `GET /v1/health` dan middleware `throttle:auth`)
15. `backend/database/migrations/2014_10_12_000000_create_users_table.php` (penyelarasan skema `users` VELOURA)
16. `backend/app/Console/Commands/TestApiEndpoints.php` (penambahan safety guard hanya boleh berjalan di database `*_test`)
17. `backend/tests/TestCase.php` (penambahan safety guard anti-eksekusi pada database development/existing)

### File Baru
1. `backend/.env.testing.example` (template environment testing tanpa secret)
2. `backend/.env.testing` *(lokal, gitignored)*
3. `database/backup_db_twinslady_dev_pre_phase1.sql` *(backup lokal terverifikasi, gitignored)*
4. `backend/app/Http/Controllers/Api/V1/HealthController.php`
5. `backend/database/migrations/2026_11_10_000001_create_categories_table.php`
6. `backend/database/migrations/2026_11_10_000002_create_products_table.php`
7. `backend/database/migrations/2026_11_10_000003_create_carts_table.php`
8. `backend/database/migrations/2026_11_10_000004_create_orders_table.php`
9. `backend/database/migrations/2026_11_10_000005_create_order_items_table.php`
10. `backend/database/migrations/2026_11_10_000006_create_payment_methods_table.php`
11. `backend/database/migrations/2026_11_10_000007_create_payments_table.php`
12. `backend/database/migrations/2026_11_10_000008_create_notifications_table.php`
13. `backend/database/migrations/2026_12_09_000001_add_operational_indexes_to_orders_payments_notifications.php`
14. `backend/tests/Feature/DatabaseSchemaCompatibilityTest.php`
15. `backend/tests/Feature/HealthAndSecurityTest.php`
16. `backend/tests/Feature/AuthAndRoleAuthorizationTest.php`
17. `backend/tests/Feature/CatalogEndpointsTest.php`
18. `lib/core/config/api_config.dart`
19. `docs/finalization/02_backend_foundation_report.md`

---

## 14. Kendala yang Masih Ditemukan

1. **PHP 8.0.30 (EOL) & 46 Advisories pada Laravel 9 / Symfony 6.0 (`BLOCKED`):** Tidak dapat diselesaikan lewat `composer update` sebelum PHP `>= 8.3` CLI dipasang di mesin pengguna.
2. **Peringatan `composer.lock` content-hash:** Karena `composer.json` diperbarui untuk mengaktifkan `audit.block: true` tanpa menjalankan `composer update` (yang secara benar akan diblokir oleh 46 advisories Laravel 9), `composer validate` menampilkan warning hash lockfile. Ini akan selesai otomatis saat upgrade Laravel 13 pada PHP 8.3+.
3. **`flutter test` terblokir di sesi terminal ini (`BLOCKED`):** Akibat variabel proxy lokal (`127.0.0.1:61908`) yang menolak upgrade WebSocket loopback `127.0.0.1` dengan HTTP 403.
4. **Konfigurasi `my.ini` XAMPP:** `bind-address="127.0.0.1"` masih berupa komentar pada `C:\xampp\mysql\bin\my.ini`.
5. **Metode Pembayaran di `db_twinslady_dev`:** Baris `DANA E-Wallet` dan `BCA Virtual Account` di `payment_methods` masih `is_active = 1` (belum diubah pada Phase 1 agar fokus pada fondasi non-destruktif; perlu diselaraskan ke QRIS-only saat Phase transaksi backend).

---

## 15. Tindakan Manual yang Diperlukan Pengguna

1. **Pasang PHP 8.3 atau 8.4 CLI terpisah (tanpa menghapus XAMPP):**
   - Unduh PHP 8.3/8.4 x64 (Thread Safe atau Non-Thread Safe) dari https://windows.php.net/download/ dan ekstrak ke `C:\tools\php84`.
   - Salin `php.ini-development` menjadi `php.ini`, lalu aktifkan ekstensi: `curl`, `fileinfo`, `mbstring`, `mysqli`, `openssl`, `pdo_mysql`, `pdo_sqlite`, `zip`.
   - Tambahkan `C:\tools\php84` ke User `PATH` Windows (sebelum/tanpa mengganti folder `C:\xampp\php` agar phpMyAdmin XAMPP tetap berjalan).
   - Verifikasi di terminal baru: `php -v` menampilkan PHP 8.3/8.4, lalu jalankan upgrade Laravel bertahap (atau ke Laravel 13) dengan `composer audit` blocking tetap aktif.
2. **Aktifkan `bind-address="127.0.0.1"` di `C:\xampp\mysql\bin\my.ini`:**
   - Hapus tanda `#` pada baris `# bind-address="127.0.0.1"` agar MariaDB hanya menerima koneksi lokal dari mesin ini.
3. **Jalankan verifikasi `flutter test` di terminal PowerShell lokal pengguna:**
   ```powershell
   cd C:\xampp\htdocs\VELOURA
   flutter test --reporter expanded
   ```
4. **Review & Commit Perubahan Lokal:**
   - Seluruh perubahan Phase 1 berada di branch lokal `phase-1-backend-foundation` dan **belum** di-commit maupun di-push otomatis.

---

## 16. Status Kesiapan Phase 2 — Real Authentication

- **Status Kesiapan Phase 2:** **PARTIAL (Siap untuk Pengembangan Lokal, Disarankan Upgrade PHP 8.3+ Sebelum Staging/Produksi)**
- **Yang Sudah Siap untuk Phase 2:**
  - Database development (`db_twinslady_dev`) dan database testing terisolasi (`db_veloura_test`) terverifikasi penuh beserta 16 migration non-destruktif dan backup terverifikasi.
  - Tabel `users` sudah memiliki kolom `auth_provider`, `provider_uid` (UNIQUE), `email` (UNIQUE nullable), `password` (nullable), dan `role`.
  - Sanctum auth lifecycle, token expiration, rate limiting `auth`, middleware `role`, health check `/api/v1/health`, CORS terkonfigurasi, dan 18 PHPUnit test sudah berjalan dan lulus.
  - `ApiConfig` berbasis `--dart-define` sudah siap dipakai pada integrasi Flutter `AuthApiRepository` di Phase 2.
- **Prasyarat Sebelum Memasang Verifikasi Firebase ID Token di Laravel (Phase 2):**
  - Verifikasi kriptografis Firebase ID Token (`kreait/firebase-php` atau verifikasi RS256 JWKS Google) akan jauh lebih bersih dan aman setelah PHP 8.3+ & Laravel versi aktif terpasang (untuk menutup 46 CVE dan menghindari konflik kompatibilitas PHP 8.0).
  - Phase 1 berhenti di sini sesuai instruksi. Phase 2 tidak dimulai otomatis.
