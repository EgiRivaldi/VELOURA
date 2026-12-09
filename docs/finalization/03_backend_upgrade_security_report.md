# VELOURA FINALIZATION: PHASE 1B REPORT (LARAVEL UPGRADE & SECURITY HARDENING)

**Proyek:** VELOURA (E-Commerce Fashion Click & Collect)  
**Workspace:** `c:\xampp\htdocs\VELOURA`  
**Branch Pengembangan Lokal:** `phase-1-backend-foundation` (checkpoint Phase 1: commit `f97c376`)  
**Tanggal Pelaksanaan:** 9 Desember 2026  
**Status Keseluruhan Phase 1B:** **PARTIAL** (Seluruh target backend PHP 8.4.28, upgrade Laravel 13.46.0, Composer Audit 0 CVE, database safety, 20/20 Laravel PHPUnit tests, live REST API, dan `flutter analyze` berstatus **PASS**; `flutter test` di terminal sesi ini masih **BLOCKED** oleh proxy loopback lokal `HTTP 403` sehingga memerlukan verifikasi manual pengguna pada PowerShell lokal)

---

## Ringkasan Status Verifikasi

| Area | Status | Bukti Pengujian Nyata |
| :--- | :---: | :--- |
| Runtime PHP & Composer | **PASS** | PHP `8.4.28` CLI NTS x64 (`C:\tools\php84\php.exe`) & Composer `2.11.3` terverifikasi aktif. |
| Checkpoint Git Phase 1 | **PASS** | Commit lokal `f97c376` pada `phase-1-backend-foundation` sebelum upgrade; 0 secret/backup masuk Git; tidak ada push/force-push. |
| Upgrade Laravel 9 -> 13 | **PASS** | `laravel/framework` `v9.52.23` -> **`v13.46.0`**, `laravel/sanctum` `v2.15.1` -> **`v4.5.0`**, `phpunit/phpunit` `9.6.38` -> **`12.5.48`**, `fruitcake/laravel-cors` dihapus. |
| Composer Security Audit | **PASS** | `composer validate --strict` **PASS**, `composer check-platform-reqs` **PASS**, `composer audit` -> **0 security advisories** dan **0 abandoned packages** (turun dari 46 advisories + 1 abandoned). |
| Database Safety (`db_twinslady_dev` & `db_veloura_test`) | **PASS** | Migration non-destruktif `expires_at` Sanctum 4 berhasil (`17/17` migration `[Ran]`), data lama `db_twinslady_dev` utuh 100%, MariaDB berjalan pada `127.0.0.1:3306`. |
| Laravel Automated Tests (`php artisan test`) | **PASS** | **20 passed, 0 failed (113 assertions, 2.05s)** pada `db_veloura_test`. |
| Live REST API Verification | **PASS** | Seluruh 7 endpoint inti + uji penolakan unauthenticated (`401`) & salah role (`403`) + validasi pagination (`422`) lulus uji HTTP live. |
| Flutter Analyze | **PASS** | `flutter pub get --offline` **PASS**; `flutter analyze --no-pub` -> **`No issues found! (94.2s)`**. |
| Flutter Test | **BLOCKED** | Terhambat proxy sesi terminal (`http_proxy=http://127.0.0.1:61908` dengan `NO_PROXY` kosong) yang mengembalikan `HTTP 403` pada koneksi loopback WebSocket `flutter_tester`. |

---

## 1. Versi PHP Aktual

- **Executable:** `C:\tools\php84\php.exe`
- **Versi:** `PHP 8.4.28 (cli) (built: Nov 18 2026 00:57:45) (NTS Visual C++ 2022 x64)`
- **Konfigurasi Aktif:** `C:\tools\php84\php.ini`
- **Ekstensi Terverifikasi:** `bcmath`, `calendar`, `ctype`, `curl`, `date`, `dom`, `fileinfo`, `filter`, `gd`, `hash`, `iconv`, `intl`, `json`, `libxml`, `mbstring`, `mysqli`, `mysqlnd`, `openssl`, `pcre`, `PDO`, `pdo_mysql`, `Phar`, `random`, `readline`, `Reflection`, `session`, `SimpleXML`, `SPL`, `standard`, `tokenizer`, `xml`, `xmlreader`, `xmlwriter`, `zip`, `zlib`.
- PHP 8.0.30 bawaan XAMPP tidak digunakan untuk menjalankan backend Laravel.

---

## 2. Versi Composer Aktual

- **Direktori:** `C:\ProgramData\ComposerSetup\bin`
- **Versi:** `Composer version 2.11.3 2026-11-24 10:14:18`
- **PHP Runtime Composer:** `PHP version 8.4.28 (C:\tools\php84\php.exe)`
- **Kebijakan Keamanan Aktif:** `config.audit.block = true`, `config.policy.advisories.block = true`, `minimum-stability = "stable"`. Tidak ada flag `--ignore-platform-reqs` maupun `--no-security-blocking` yang digunakan.

---

## 3. Versi Laravel Sebelum dan Sesudah Upgrade

- **Sebelum Upgrade (Phase 1):** `Laravel Framework 9.52.23` (PHP `8.0.30`, EOL)
- **Sesudah Upgrade (Phase 1B):** **`Laravel Framework 13.46.0`** (PHP `8.4.28`, didukung resmi)
- **Catatan Strategi Upgrade:** Breaking changes dievaluasi berurutan sesuai panduan resmi Laravel `9 -> 10 -> 11 -> 12 -> 13`. Karena versi perantara Laravel 10/11 memiliki batas kompatibilitas PHP/security advisory berbeda, penyesuaian kode dilakukan menyeluruh mengikuti seluruh upgrade guide lalu dependency diselesaikan langsung ke target aman Laravel `13.46.0` tanpa menginstal versi rentan.

---

## 4. Dependency yang Diperbarui

Total operasi `composer.lock`: **10 installs, 67 updates, 15 removals**. Paket utama yang diperbarui:

| Package | Versi Sebelum | Versi Sesudah | Keterangan |
| :--- | :--- | :--- | :--- |
| `php` constraint (`composer.json`) | `^8.0` (`platform: 8.0.30`) | `^8.3` (`platform: 8.4.28`) | Syarat minimum Laravel 13 |
| `laravel/framework` | `v9.52.23` | **`v13.46.0`** | Menutup seluruh 29 CVE Laravel 9 |
| `laravel/sanctum` | `v2.15.1` | **`v4.5.0`** | Kompatibel Laravel 13 + dukungan kolom `expires_at` |
| `laravel/tinker` | `v2.11.1` | **`v3.2.0`** | REPL Artisan untuk Laravel 13 |
| `guzzlehttp/guzzle` | `7.16.1` | **`7.17.4`** | HTTP client |
| `nesbot/carbon` | `2.73.0` | **`3.15.2`** | Carbon v3 (standar Laravel 11-13) |
| `monolog/monolog` | `2.11.1` | **`3.13.0`** | Logging engine v3 |
| `nunomaduro/collision` | `v6.4.0` | **`v8.9.6`** | Test & CLI error reporter Laravel 13 |
| `phpunit/phpunit` | `9.6.38` | **`12.5.48`** | PHPUnit 12 |
| `symfony/*` (`http-foundation`, `http-kernel`, `routing`, `mime`, `mailer`, `process`, `console`, dll.) | `v6.0.19` / `v6.0.20` | **`v8.2.0`** | Menutup seluruh 17 CVE Symfony 6.0 |
| `fakerphp/faker` | `v1.24.1` | `v1.24.1` (`^1.24`) | Tetap kompatibel |
| `mockery/mockery` | `1.6.15` | `1.6.15` (`^1.6`) | Tetap kompatibel |

---

## 5. Dependency yang Dihapus

| Package | Alasan Penghapusan |
| :--- | :--- |
| `fruitcake/laravel-cors` (`v2.2.0`) & `asm89/stack-cors` (`v2.4.0`) | Paket abandoned; digantikan middleware CORS bawaan Laravel `\Illuminate\Http\Middleware\HandleCors::class` (menggunakan `fruitcake/php-cors v1.4.0` bawaan framework). |
| `spatie/laravel-ignition` (`1.7.2`), `spatie/ignition`, `spatie/flare-client-php`, `spatie/backtrace` | Tidak lagi digunakan pada Laravel 11-13 (digantikan exception renderer bawaan Laravel). |
| `laravel/sail` (`v1.70.0`) | Dev tool Docker tidak digunakan pada workflow lokal XAMPP/PHP CLI; penghapusan mengurangi permukaan dependency yang tidak perlu. |
| Transitive legacy (`symfony/polyfill-php81`, `symfony/polyfill-uuid`, `symfony/yaml`, `doctrine/deprecations`, `doctrine/instantiator`, beberapa `sebastian/*` lama) | Tidak lagi dibutuhkan pada PHP 8.4 dan PHPUnit 12. |

---

## 6. Breaking Changes yang Ditangani (Laravel 9 -> 10 -> 11 -> 12 -> 13)

1. **Middleware CORS Bawaan (Laravel 10+):** Mengganti `\Fruitcake\Cors\HandleCors::class` menjadi `\Illuminate\Http\Middleware\HandleCors::class` di `backend/app/Http/Kernel.php`.
2. **Rename `$routeMiddleware` -> `$middlewareAliases` (Laravel 10-13):** Memperbarui properti di `backend/app/Http/Kernel.php` sambil tetap mempertahankan struktur Kernel/Provider existing tanpa rewrite skeleton yang tidak perlu.
3. **Request Forgery Protection (`PreventRequestForgery`, Laravel 13):** Memperbarui `backend/app/Http/Middleware/VerifyCsrfToken.php` agar mewarisi `Illuminate\Foundation\Http\Middleware\PreventRequestForgery`.
4. **Sanctum 4 Middleware & Kolom `expires_at` (Laravel 11-13):**
   - Memperbarui array `'middleware'` pada `backend/config/sanctum.php` ke format Sanctum 4 (`authenticate_session`, `encrypt_cookies`, `validate_csrf_token`).
   - Menambahkan migration non-destruktif `2026_12_09_000002_add_expires_at_to_personal_access_tokens_table.php` untuk menambahkan kolom `expires_at` (nullable + index) pada database existing `db_twinslady_dev` dan `db_veloura_test`, serta menambahkan kolom `expires_at` dan guard `!Schema::hasTable` pada `2019_12_14_000001_create_personal_access_tokens_table.php`.
5. **Default Service Providers (Laravel 10-13):** Memperbarui `backend/config/app.php` untuk menggunakan `ServiceProvider::defaultProviders()->merge([...])->toArray()` agar seluruh provider internal Laravel 13 dimuat otomatis bersama `App\Providers\*`.
6. **Skema `phpunit.xml` (PHPUnit 10-12):** Menghapus atribut `processUncoveredFiles="true"` yang dihapus di PHPUnit 10+, mengganti `<coverage>` dengan `<source>`, serta menambahkan `CACHE_STORE=array` (konvensi Laravel 11-13 di samping `CACHE_DRIVER=array`).
7. **Pembersihan Bootstrap Cache:** Menghapus cache `backend/bootstrap/cache/*.php` lama sebelum `composer update` agar referensi provider Laravel 9 (`Fruitcake\Cors`, `Spatie\LaravelIgnition`) tidak mengganggu `package:discover`.

---

## 7. Hasil Composer Audit Sebelum dan Sesudah

| Pemeriksaan | Sebelum (Phase 1 / Laravel 9) | Sesudah (Phase 1B / Laravel 13) | Status |
| :--- | :--- | :--- | :---: |
| `composer validate --strict` | Warning lockfile mismatch | `./composer.json is valid` (`exit 0`) | **PASS** |
| `composer check-platform-reqs` | PHP 8.0.30 (EOL) | PHP 8.4.28, semua ekstensi `success` (`exit 0`) | **PASS** |
| `composer audit` | **46 security advisories (7 package)** + **1 abandoned package** (`exit 1`) | **`No security vulnerability advisories found.`** + **0 abandoned packages** (`exit 0`) | **PASS** |

---

## 8. Sisa Security Advisory & Evaluasi Hardening

- **Sisa Security Advisory Composer:** **0** (nihil).
- **Verifikasi Kontrol Keamanan Backend:**
  - **Sanctum Token Expiration:** Aktif (`SANCTUM_TOKEN_EXPIRATION=1440` menit di `config/sanctum.php`), kolom `expires_at` tersedia, dan penolakan token kedaluwarsa (`401`) teruji di PHPUnit.
  - **Password Hashing:** Bcrypt (`Hash::make` / `Hash::check`) dengan guard password `null` untuk akun Google-only.
  - **Role-Based Authorization:** Middleware `EnsureUserHasRole` aktif melalui `$middlewareAliases['role']`, teruji untuk Guest (`401`), Customer (`403`), Admin (`200`/`403`), Super Admin (`200`/`200`).
  - **API Rate Limiting:** Limiter `api` (`60/menit` berdasarkan `getKey()` = `id_user` atau IP) dan limiter `auth` (`10/menit` per `email|IP`) aktif; penolakan `429` teruji otomatis di PHPUnit.
  - **CORS Configuration:** Allowlist berbasis environment (`CORS_ALLOWED_ORIGINS` dan `CORS_ALLOWED_ORIGIN_PATTERNS`), origin tidak dikenal ditolak header `Access-Control-Allow-Origin`.
  - **Request Validation & Public Exposure:** Validasi ketat pada register/login/pagination (`per_page` `1..50`, `sort_by` allowlist); produk nonaktif (`is_available = false`) dan varian nonaktif (`is_active = false`) tidak diekspos pada endpoint publik.
  - **Error Response & Secret Management:** `/api/*` selalu mengembalikan JSON terstruktur (`401`/`404`/`405`/`429`) tanpa redirect HTML; `.env`, `.env.testing`, dan `database/*.sql` tetap gitignored; `APP_DEBUG=false` dipaksa saat testing (`phpunit.xml`) dan wajib `false` pada staging/produksi.
  - **SQL Injection & Mass Assignment Protection:** Seluruh query memakai Eloquent/parameterized bindings dan `$fillable` eksplisit di seluruh model; `role` pada register publik selalu dipaksa `'customer'` di sisi server.

---

## 9. Status Database Development

- **Nama Database:** `db_twinslady_dev` (MariaDB `10.4.32-MariaDB`, host `127.0.0.1:3306`)
- **Status:** **PASS**
- **Kompatibilitas Laravel 13 & MariaDB 10.4.32:** Seluruh query baca, migrasi non-destruktif (`2026_12_09_000002`), dan 17 status migration (`[Ran]`) berjalan tanpa error.
- **Integritas Data Lama:** Terverifikasi utuh 100% (`users = 7`, `categories = 4`, `products = 8`, `product_variants = 29`, `payment_methods = 3`). Backup pre-Phase 1 (`database/backup_db_twinslady_dev_pre_phase1.sql`, `54,572 bytes`) tetap tersedia dan tidak tersentuh.
- **Bind Address & Rencana Produksi:**
  - Instance MariaDB yang dijalankan sesi ini diikat secara eksplisit ke `--bind-address=127.0.0.1`.
  - Pada `C:\xampp\mysql\bin\my.ini`, baris `# bind-address="127.0.0.1"` masih dikomentari sehingga tetap perlu diaktifkan manual oleh pengguna agar aman saat dinyalakan melalui XAMPP Control Panel.
  - **Catatan Upgrade Produksi:** MariaDB `10.4.32` sudah melewati masa dukungan penuh (*End-of-Life*). Meskipun masih kompatibel untuk pengembangan lokal bersama Laravel 13, **upgrade ke MariaDB 10.11 LTS / 11.4 LTS (atau MySQL 8.0/8.4 LTS) wajib direncanakan sebelum deployment produksi**.

---

## 10. Status Database Testing

- **Nama Database:** `db_veloura_test` (MariaDB `10.4.32-MariaDB`, host `127.0.0.1:3306`)
- **Status:** **PASS**
- **Isolasi:** Dipaksa lewat `phpunit.xml` (`force="true"`) dan `backend/.env.testing` serta dilindungi runtime guard di `backend/tests/TestCase.php` dan `TestApiEndpoints.php`.
- **Migrasi:** Seluruh **17 migration** (termasuk `expires_at` Sanctum 4) terpasang dan teruji. Setelah seluruh pengujian selesai, `db_veloura_test.users = 0` (bersih).

---

## 11. Hasil Laravel Test

- **Perintah:** `php artisan test` (PHP `8.4.28`, Laravel `13.46.0`, PHPUnit `12.5.48`)
- **Target Database:** `db_veloura_test`
- **Status:** **PASS (`20 passed`, `0 failed`, `113 assertions`, durasi `2.05s`)**
- **Daftar Test Lulus:**
  - `Tests\Unit\ExampleTest`: 1 passed
  - `Tests\Feature\ExampleTest`: 1 passed
  - `Tests\Feature\DatabaseSchemaCompatibilityTest`: 3 passed (termasuk verifikasi kolom `personal_access_tokens.expires_at`)
  - `Tests\Feature\HealthAndSecurityTest`: 3 passed
  - `Tests\Feature\CatalogEndpointsTest`: 3 passed
  - `Tests\Feature\AuthAndRoleAuthorizationTest`: 9 passed (termasuk 2 regression test baru: penolakan token kedaluwarsa `401` dan rate limiting auth `429`)

---

## 12. Hasil Pengujian REST API (Live HTTP)

### A. Server Development Lokal (`http://127.0.0.1:8000` -> `db_twinslady_dev`, Read-Only)

| Endpoint | Status HTTP | Status | Catatan |
| :--- | :---: | :---: | :--- |
| `GET /api/v1/health` | `200 OK` | **PASS** | `{"success":true,"status":"ok","service":"veloura-api","database":"connected",...}` |
| `GET /api/v1/categories` | `200 OK` | **PASS** | Mengembalikan 4 kategori aktif |
| `GET /api/v1/products?per_page=2` | `200 OK` | **PASS** | Mengembalikan katalog produk aktif terpaginasi |
| `GET /api/v1/products?per_page=100` | `422 Unprocessable Entity` | **PASS** | Validasi batas `per_page <= 50` bekerja |
| `GET /api/v1/auth/me` (tanpa token) | `401 Unauthorized` | **PASS** | Penolakan unauthenticated dalam JSON |

### B. Server Testing Terisolasi (`http://127.0.0.1:8001` -> `db_veloura_test`, Mutating Auth Flow)

| Endpoint | Status HTTP | Status | Catatan |
| :--- | :---: | :---: | :--- |
| `POST /api/v1/auth/register` (dengan percobaan `role=super_admin`) | `201 Created` | **PASS** | Akun dibuat dengan `role=customer` (eskalasi diabaikan) |
| `POST /api/v1/auth/login` | `200 OK` | **PASS** | Token Sanctum 4 diterbitkan |
| `GET /api/v1/auth/me` (Bearer token) | `200 OK` | **PASS** | Profil `phase1b.live@veloura.test` dikembalikan |
| `GET /api/v1/admin/ping` (token customer) | `403 Forbidden` | **PASS** | Penolakan akses role salah |
| `GET /api/v1/super-admin/ping` (token customer) | `403 Forbidden` | **PASS** | Penolakan akses role salah |
| `POST /api/v1/auth/logout` | `200 OK` | **PASS** | Token dicabut dari `personal_access_tokens` |
| `GET /api/v1/auth/me` (token pasca-logout) | `401 Unauthorized` | **PASS** | Token yang dicabut langsung ditolak |

*(Server sementara port `8001` sudah dihentikan dan baris uji di `db_veloura_test` sudah dibersihkan; server lokal Laravel 13 di `127.0.0.1:8000` berjalan dengan PHP `8.4.28`.)*

---

## 13. Hasil Flutter Analyze

- **`flutter pub get` (online):** Timeout/hang >3 menit pada proxy sesi terminal ini; diverifikasi melalui `flutter pub get --offline` -> **PASS (`Got dependencies!`, exit 0)**.
- **`flutter analyze --no-pub`:** **PASS (`No issues found!`, `94.2s`, exit 0)**.
- Tidak ada file UI, tema, branding, routing, atau Mock Repository Flutter yang diubah pada Phase 1B.

---

## 14. Hasil Flutter Test

- **Status:** **BLOCKED** (pada sesi terminal Agent ini)
- **Penyebab:** Variabel environment sesi memiliki `http_proxy=http://127.0.0.1:61908` dan `https_proxy=http://127.0.0.1:61908` dengan `NO_PROXY` kosong. Koneksi loopback WebSocket internal `flutter_tester` (`http://127.0.0.1:<port>#`) ditolak proxy dengan `HTTP status code: 403`. Sesuai aturan keamanan, konfigurasi proxy/jaringan tidak di-bypass.
- **Perintah Verifikasi Manual Pengguna (PowerShell lokal):**
  ```powershell
  cd C:\xampp\htdocs\VELOURA
  flutter pub get
  flutter analyze
  flutter test --reporter expanded
  ```

---

## 15. Daftar File yang Dibuat dan Diubah (Phase 1B)

### File Diubah
1. `backend/composer.json` (upgrade ke Laravel 13.x, Sanctum 4.x, Tinker 3.x, Collision 8.x, PHPUnit 12.x, PHP `^8.3` / platform `8.4.28`, `minimum-stability: stable`, hapus `fruitcake/laravel-cors`, `spatie/laravel-ignition`, `laravel/sail`)
2. `backend/composer.lock` (diperbarui bersih lewat `composer update --with-all-dependencies`, 0 CVE)
3. `backend/app/Http/Kernel.php` (`HandleCors` bawaan Laravel & `$middlewareAliases`)
4. `backend/app/Http/Middleware/VerifyCsrfToken.php` (mewarisi `PreventRequestForgery` Laravel 13)
5. `backend/config/sanctum.php` (middleware mapping Sanctum 4)
6. `backend/config/app.php` (`ServiceProvider::defaultProviders()->merge(...)`)
7. `backend/database/migrations/2019_12_14_000001_create_personal_access_tokens_table.php` (guard `!Schema::hasTable` & kolom `expires_at` untuk fresh install)
8. `backend/phpunit.xml` (skema PHPUnit 12 + `CACHE_STORE=array`)
9. `backend/tests/Feature/AuthAndRoleAuthorizationTest.php` (+2 regression test: token kedaluwarsa & auth rate limiting)
10. `backend/tests/Feature/DatabaseSchemaCompatibilityTest.php` (+assertion kolom `personal_access_tokens.expires_at`)

### File Baru
1. `backend/database/migrations/2026_12_09_000002_add_expires_at_to_personal_access_tokens_table.php` (migration non-destruktif untuk Sanctum 4 pada DB existing)
2. `docs/finalization/03_backend_upgrade_security_report.md` (laporan Phase 1B ini)

---

## 16. Kendala dan Tindakan Manual Pengguna

1. **Permanenkan PATH PHP 8.4 & Composer (Disarankan):** Tambahkan `C:\tools\php84` dan `C:\ProgramData\ComposerSetup\bin` ke User `PATH` Windows secara permanen agar setiap terminal baru otomatis memakai PHP 8.4.28 tanpa perlu menyetel `$env:Path` manual (XAMPP tidak perlu dihapus).
2. **Aktifkan `bind-address="127.0.0.1"` di `C:\xampp\mysql\bin\my.ini`:** Hapus tanda `#` pada baris 46 lalu restart MariaDB bila dijalankan dari XAMPP Control Panel agar port `3306` hanya mendengar pada loopback lokal.
3. **Jalankan `flutter test --reporter expanded` di PowerShell lokal:** Untuk mengonfirmasi penuh seluruh suite test Flutter di luar proxy loopback sesi ini.
4. **Rencana Upgrade MariaDB sebelum Produksi:** Rencanakan perpindahan dari MariaDB `10.4.32` (EOL) ke MariaDB `10.11 LTS` / `11.4 LTS` atau MySQL `8.0/8.4 LTS` sebelum deployment produksi.
5. **Review & Commit Lokal:** Perubahan Phase 1B pada branch `phase-1-backend-foundation` belum di-commit atau di-push ke GitHub.

---

## 17. Status Kesiapan Phase 2 — Real Authentication

- **Status Kesiapan Phase 2:** **PASS (SIAP LANJUT KE PHASE 2)**
- **Alasan:**
  - Backend telah berjalan stabil di **PHP 8.4.28** + **Laravel 13.46.0** + **Sanctum 4.5.0** dengan **0 security advisories** dan **0 abandoned packages**.
  - Fondasi database (`db_twinslady_dev` & `db_veloura_test`), 17 migration non-destruktif (termasuk kolom `users.provider_uid` dan `personal_access_tokens.expires_at`), serta 20 automated PHPUnit tests seluruhnya **PASS**.
  - Library verifikasi Firebase ID Token (RS256 JWKS / `kreait/firebase-php` atau JWT verifier modern) kini dapat dipasang secara aman di atas PHP 8.4 dan Laravel 13 tanpa konflik versi maupun CVE legacy.
  - Sesuai instruksi, pengerjaan **berhenti di akhir Phase 1B** dan tidak otomatis memulai Phase 2.
