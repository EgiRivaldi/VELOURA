# VELOURA FINALIZATION: PHASE 2 REPORT (REAL AUTHENTICATION & USER MANAGEMENT FOUNDATION)

**Proyek:** VELOURA (E-Commerce Fashion Click & Collect)  
**Workspace:** `c:\xampp\htdocs\VELOURA`  
**Branch Pengembangan Lokal:** `phase-2-real-authentication` (dari checkpoint Phase 1B `86ed41a`)  
**Tanggal Pelaksanaan:** 9 Desember 2026  
**Status Keseluruhan Phase 2:** **PARTIAL** (Seluruh implementasi autentikasi nyata backend Laravel 13 + verifikasi kriptografis RS256 Firebase ID Token + SPA HttpOnly session cookie/CSRF + Flutter `ApiClient`/`ApiAuthRepository` + penghapusan Mode Demo + isolasi data dummy + 34/34 Laravel PHPUnit tests + Composer Audit 0 CVE + `flutter analyze` **PASS**; pengujian manual Google Sign-In browser nyata di `http://localhost:8080` menunggu interaksi akun Google pengguna, SMTP email reset belum terhubung server SMTP nyata, dan `flutter test` di terminal sesi ini masih **BLOCKED** oleh proxy loopback lokal `HTTP 403`)

---

## Ringkasan Status Verifikasi

| Area Evaluasi | Status | Bukti Pengujian Nyata |
| :--- | :---: | :--- |
| Checkpoint Git & Branch Phase 2 | **PASS** | Checkpoint Phase 1B commit `86ed41a`; pengembangan berjalan pada branch lokal `phase-2-real-authentication`; tidak ada push otomatis atau file sensitif di Git. |
| Real Customer Registration (`POST /api/v1/auth/register`) | **PASS** | Terhubung ke MariaDB, hash Bcrypt, role dipaksa `customer`, validasi email unik & password min 8 karakter, teruji di PHPUnit. |
| Real Email/Password Login & Portal Scope | **PASS** | Portal Customer (`portal=customer`) dan Portal Admin (`portal=admin`) terpisah di server; akun nonaktif (`is_active=false`) ditolak `403`. |
| Firebase Google Auth & Account Linking | **PARTIAL** | Verifikasi kriptografis RS256 (`firebase/php-jwt v7.3.0`), anti-duplikasi UID, konflik linking `409` + bukti password, dan proteksi anti-takeover Admin lulus 100% di PHPUnit (RSA-2048 nyata). Pengujian popup akun Google nyata di browser menunggu eksekusi manual pengguna (lihat panduan E2E). |
| SPA Stateful Cookie Session & CSRF | **PASS** | `EnsureFrontendRequestsAreStateful`, `CORS supports_credentials=true`, `GET /sanctum/csrf-cookie` terverifikasi live (`HTTP 204`, `XSRF-TOKEN`, session `HttpOnly`), `419` auto-retry di `ApiClient`, zero token di `localStorage`. |
| Role-Based Access Control (Backend & GoRouter) | **PASS** | Middleware `EnsureAccountIsActive` + `EnsureUserHasRole` di backend dan `routerProvider` (`evaluateRouteRedirect`) di GoRouter. |
| Official Super Admin & Admin Provisioning | **PASS** | Command interaktif `php artisan veloura:create-super-admin` & `veloura:create-admin` dengan input password tersembunyi teruji di PHPUnit. |
| Penghapusan Demo Mode & Isolasi Data Dummy | **PASS** | Panel Mode Demo, tombol role cepat, Kredensial Demo Cepat, `loginAsRole()`, dan fallback hardcoded dihapus dari mode operasional; akun nyata terisolasi dari pesanan/statistik/alamat/wishlist/notifikasi dummy. |
| Profile & Forgot/Reset Password | **PARTIAL** | `/auth/me` & `PUT /api/v1/auth/profile` aktif penuh; Laravel Password Broker (`password_reset_tokens`) + panduan akun Google-only lulus PHPUnit; pengiriman email nyata menunggu konfigurasi SMTP. |
| Composer Audit & Platform Check | **PASS** | `composer validate --strict`, `composer check-platform-reqs`, `composer audit` -> **0 security advisories**, **0 abandoned packages**. |
| Laravel Automated Tests (`php artisan test`) | **PASS** | **34 passed, 0 failed (203 assertions)** pada database testing terisolasi `db_veloura_test`. |
| Flutter Analyze | **PASS** | `flutter analyze --no-pub` -> **`No issues found! (5.9s)`**. |
| Flutter Test | **BLOCKED** | Terhambat proxy sesi terminal (`http_proxy=http://127.0.0.1:61908`, `NO_PROXY` kosong) yang mengembalikan `HTTP 403` pada koneksi loopback WebSocket `flutter_tester`. |

---

## 1. Kondisi Autentikasi Sebelum dan Sesudah

| Aspek | Sebelum Phase 2 | Sesudah Phase 2 |
| :--- | :--- | :--- |
| Implementasi Default `authRepositoryProvider` | `MockAuthRepository` (in-memory, menerima password non-kosong apa pun) | `ApiAuthRepository` + `ApiClient` (terhubung ke Laravel 13 & MariaDB) |
| Mode Demo & Kredensial Cepat | Panel Mode Demo di `LoginScreen` (`loginAsRole`), Kredensial Demo Cepat di `AdminLoginScreen`, kredensial demo di `AppConstants` | Dihapus sepenuhnya dari mode operasional; `MockAuthRepository` diisolasi khusus sebagai `@visibleForTesting` fixture |
| Google Authentication | Firebase Web Auth saja (`backendSynced: false`), tidak diverifikasi backend | Firebase ID Token dikirim ke `POST /api/v1/auth/firebase`, diverifikasi kriptografis RS256 oleh Laravel, tersimpan pada `users.provider_uid` |
| Sesi & Pemulihan Sesi | Bergantung pada state memori / `FirebaseAuth.currentUser` | Sumber kebenaran tunggal dari backend (`GET /api/v1/auth/me`) dengan Sanctum SPA HttpOnly cookie + CSRF di Web dan Bearer token in-memory di non-Web |
| Route Guard GoRouter | Tidak ada `redirect` guard di `appRouter` | `routerProvider` dengan `evaluateRouteRedirect` memisahkan Guest, Customer, Admin, dan Super Admin |
| Profil & Lupa Password | `EditProfileScreen` menyimpan di memori dengan fallback `'Egi Rivaldi'`; Lupa Password hanya SnackBar | `EditProfileScreen` memanggil `PUT /api/v1/auth/profile`; `ForgotPasswordScreen` terhubung ke Laravel Password Broker (`/auth/forgot-password` & `/auth/reset-password`) |
| Data Dummy pada Akun Nyata | Akun baru menerima 2 alamat hardcoded, 2 wishlist sampel, pesanan/omzet dummy di Admin/Super Admin | Akun nyata (`isBackendSynced == true`) terisolasi penuh (empty state jujur, checkout mock diblokir) |

---

## 2. Daftar `MockAuthRepository` yang Diganti atau Diisolasi

- **Diganti di Runtime Operasional:** `lib/features/auth/auth_provider.dart` sekarang mengembalikan `ApiAuthRepository(ref.watch(apiClientProvider))` secara default (tidak ada fallback ke mock ketika backend gagal).
- **Diisolasi sebagai Test Fixture:** `MockAuthRepository` di `lib/data/repositories/auth_repository.dart` ditandai `@visibleForTesting`, metode bypass `loginAsRole()` dihapus, dan hanya digunakan ketika test secara eksplisit meng-override `authRepositoryProvider`.
- **Akun Demo/Test Existing di `db_twinslady_dev.users` (Dilaporkan Tanpa Dihapus):**
  1. `id_user=1`: `owner@twinslady.test` (`super_admin`, seed Tahap 4B)
  2. `id_user=2`: `admin@twinslady.test` (`admin`, seed Tahap 4B)
  3. `id_user=3`: `customer@twinslady.test` (`customer`, seed Tahap 4B)
  4. `id_user=4, 6`: `test_cust_*@twinslady.test` (`customer`, sisa pengujian command lama)
  5. `id_user=5, 7`: `attacker_*@twinslady.test` (`customer`, sisa pengujian command lama)
  - Seluruh baris historis tersebut **tidak dihapus** secara sepihak. Setelah akun resmi dibuat melalui `veloura:create-super-admin` dan `veloura:create-admin`, akun demo lama dapat dinonaktifkan secara aman (`UPDATE users SET is_active = 0 WHERE email LIKE '%@twinslady.test'`) atas persetujuan pengguna.

---

## 3. Endpoint Autentikasi

| Method | Endpoint | Middleware | Fungsi |
| :--- | :--- | :--- | :--- |
| `GET` | `/sanctum/csrf-cookie` | `web` | Inisialisasi cookie `XSRF-TOKEN` & session cookie `HttpOnly` untuk SPA Flutter Web |
| `POST` | `/api/v1/auth/register` | `api`, `throttle:auth` | Registrasi Customer nyata (role dipaksa `customer`) |
| `POST` | `/api/v1/auth/login` | `api`, `throttle:auth` | Login email/username + password dengan validasi `is_active` & `portal` (`customer`/`admin`) |
| `POST` | `/api/v1/auth/firebase` | `api`, `throttle:auth` | Login/registrasi Customer Google via verifikasi kriptografis RS256 Firebase ID Token |
| `POST` | `/api/v1/auth/firebase/link` | `api`, `throttle:auth` | Penautan eksplisit akun Google ke akun Customer lokal dengan bukti password lokal |
| `POST` | `/api/v1/auth/forgot-password` | `api`, `throttle:auth` | Permintaan reset password via Laravel Password Broker (menolak akun Google-only dengan panduan Google) |
| `POST` | `/api/v1/auth/reset-password` | `api`, `throttle:auth` | Reset password dengan token sekali pakai terbatas waktu + pencabutan token sesi lama |
| `GET` | `/api/v1/auth/me` | `api`, `auth:sanctum`, `active` | Mengambil profil terotorisasi dari database (sumber kebenaran pemulihan sesi) |
| `PUT` | `/api/v1/auth/profile` | `api`, `auth:sanctum`, `active` | Memperbarui `full_name`, `phone_number`, `profile_photo` (email & role immutable) |
| `POST` | `/api/v1/auth/logout` | `api`, `auth:sanctum` | Mencabut PersonalAccessToken (jika ada) serta invalidasi & regenerasi session SPA |

---

## 4. Struktur Request dan Response

### Contoh Response User Standar (`data.user`)
```json
{
  "id_user": 8,
  "full_name": "Nadia Putri",
  "username": null,
  "email": "nadia@example.com",
  "role": "customer",
  "phone_number": "081234567890",
  "profile_photo": null,
  "auth_provider": "manual",
  "firebase_uid": null,
  "is_active": true,
  "email_verified": false,
  "has_password": true,
  "created_at": "2026-12-09T03:45:00+00:00"
}
```

- **SPA Cookie Mode (`Origin: http://localhost:8080`):** Mengembalikan `data.session_mode = "cookie"` tanpa `data.token` (sesi disimpan pada HttpOnly session cookie browser).
- **Stateless Token Mode (Native/Test):** Mengembalikan `data.session_mode = "token"` dan `data.token` (Sanctum Personal Access Token dengan masa berlaku `SANCTUM_TOKEN_EXPIRATION`).
- **Konflik Account Linking (`POST /api/v1/auth/firebase` -> HTTP `409`):**
  ```json
  {
    "success": false,
    "code": "account_linking_required",
    "message": "Email ini sudah terdaftar dengan akun lokal. Masukkan password akun VELOURA Anda untuk menautkan akun Google secara aman.",
    "data": { "email": "user@example.com" }
  }
  ```

---

## 5. Perubahan Database

Migration non-destruktif baru: `backend/database/migrations/2026_12_09_000003_add_phase2_auth_columns_and_tables.php` (terpasang di `db_veloura_test` dan `db_twinslady_dev`, total **18/18 migration `[Ran]`**):

1. Tabel `users` (non-destruktif, guarded dengan `!Schema::hasColumn`):
   - `email_verified_at` (`DATETIME NULL`)
   - `remember_token` (`VARCHAR(100) NULL`)
   - `is_active` (`TINYINT(1) NOT NULL DEFAULT 1`)
   - Kolom identitas eksternal existing `users.provider_uid` (`VARCHAR(150) UNIQUE NULL`) dan `users.auth_provider` (`VARCHAR(20) NOT NULL DEFAULT 'manual'`) dipertahankan sebagai penyimpan unik Firebase UID (terekspos sebagai `firebase_uid` pada API/model tanpa duplikasi kolom).
2. Tabel baru `password_reset_tokens` (`email` PK, `token`, `created_at`) untuk Laravel 13 Password Broker.
3. Tabel baru `sessions` (`id` PK, `user_id` signed `int(11)` indexed, `ip_address`, `user_agent`, `payload`, `last_activity`) untuk dukungan session database bila diperlukan.
4. Data historis pada `db_twinslady_dev` tetap utuh 100%; tidak ada perintah destruktif dijalankan.

---

## 6. Implementasi Registrasi

- **Frontend:** `lib/features/auth/register_screen.dart` memvalidasi nama minimal 3 karakter, email valid, password minimal 8 karakter, dan konfirmasi password cocok, lalu memanggil `ApiAuthRepository.register()`.
- **Backend:** `AuthController::register()` menormalisasi email ke lowercase/trim, memvalidasi keunikan email/phone/username, melakukan hashing dengan `Hash::make()` (Bcrypt), memaksa `role = 'customer'`, menetapkan `is_active = true`, menyimpan permanen ke tabel `users`, dan membentuk sesi autentikasi.

---

## 7. Implementasi Login

- **Customer Login (`lib/features/auth/login_screen.dart`):** Mengirim `portal: "customer"` ke `POST /api/v1/auth/login`. Jika akun adalah `admin`/`super_admin`, server menolak dengan HTTP `403` (`portal_mismatch`).
- **Admin Login (`lib/features/auth/admin_login_screen.dart`):** Mengirim `portal: "admin"` ke `POST /api/v1/auth/login`. Jika akun adalah `customer`, server menolak dengan HTTP `403` (`portal_mismatch`).
- **Proteksi Umum:** Pesan error `401` generik (`"Email atau kata sandi tidak valid."`), penolakan akun nonaktif (`403 account_inactive`), dan rate limiting `throttle:auth` (maksimal 10 percobaan/menit per `email|IP`).

---

## 8. Implementasi Firebase Google Login

- **Proyek Firebase:** Tetap menggunakan proyek existing `veloura-13191` (`lib/firebase_options.dart` tidak diubah).
- **Library Backend:** `firebase/php-jwt` (`v7.3.0`, 0 CVE) dengan implementasi `App\Services\Auth\GooglePublicKeyFirebaseVerifier`.
- **Verifikasi Kriptografis yang Diterapkan:**
  1. Format 3-segmen JWT, header `alg === 'RS256'`, dan `kid` non-kosong.
  2. Pengambilan sertifikat publik X.509 resmi Google (`https://www.googleapis.com/robot/v1/metadata/x509/securetoken@system.gserviceaccount.com`) dengan caching berbasis `Cache-Control: max-age` + retry rotasi kunci.
  3. Verifikasi tanda tangan kriptografis RS256 via `JWT::decode()` + OpenSSL.
  4. Validasi `aud === 'veloura-13191'`, `iss === 'https://securetoken.google.com/veloura-13191'`, `exp > now`, `iat <= now + 60`, `auth_time <= now + 60`, `sub` valid (`<= 128` karakter), `email_verified === true`, dan `firebase.sign_in_provider === 'google.com'`.
- **Batasan yang Didokumentasikan Secara Jujur:** Pemeriksaan *revocation* token dan status *disabled* di sisi Firebase Admin API memerlukan file kredensial **Firebase Service Account** (`kreait/firebase-php` / Google Admin SDK). Saat ini pemeriksaan status aktif menggunakan `users.is_active` di MariaDB; pemeriksaan revocation sisi Firebase belum diaktifkan tanpa Service Account dan tidak diklaim aktif.

---

## 9. Account Linking

- Jika akun Google memiliki `email` yang sudah terdaftar sebagai akun Customer lokal tanpa `provider_uid`, `POST /api/v1/auth/firebase` **tidak menggabungkan akun secara otomatis** dan mengembalikan `HTTP 409 (account_linking_required)`.
- Di Flutter (`LoginScreen` & `RegisterScreen`), dialog **Tautkan Akun Google** meminta password akun VELOURA lokal sebagai bukti kepemilikan dan mengirimkannya bersama Firebase ID Token ke `POST /api/v1/auth/firebase/link`.
- Akun `admin` dan `super_admin` diblokir keras (`HTTP 403`) baik dari `POST /api/v1/auth/firebase` maupun `POST /api/v1/auth/firebase/link`.

---

## 10. Session Management

- **Flutter Web (SPA First-Party):** `ApiClient` memakai `BrowserClient()..withCredentials = true`, memanggil `GET /sanctum/csrf-cookie` sebelum request mutating, menyertakan header `X-XSRF-TOKEN` dari cookie, melakukan retry otomatis satu kali bila terjadi `HTTP 419`, dan **tidak menyimpan token di `localStorage`**.
- **Host Compatibility:** Default `ApiConfig.baseUrl` pada Web adalah `http://localhost:8000/api/v1` agar cocok dengan `http://localhost:8080` sehingga cookie `SameSite=Lax` + `HttpOnly` aktif.
- **Pemulihan Sesi & Logout:** `SplashScreen` memulihkan sesi melalui `GET /api/v1/auth/me` (tidak mengandalkan `FirebaseAuth.currentUser`). Saat logout, `AuthSessionController.logout()` memanggil `POST /api/v1/auth/logout` (invalidasi sesi Laravel + pencabutan token) dan `FirebaseAuth.instance.signOut()` secara konsisten.

---

## 11. Role-Based Access Control

- **Backend:** Middleware `active` (`EnsureAccountIsActive`) + `role:...` (`EnsureUserHasRole`) melindungi seluruh endpoint privat, admin (`/api/v1/admin/*`), dan super admin (`/api/v1/super-admin/*`).
- **Frontend:** `routerProvider` di `lib/core/router/app_router.dart` menggunakan `evaluateRouteRedirect()` + `refreshListenable` untuk mengarahkan tamu ke `/login` atau `/admin-login`, memblokir Customer dari rute `/admin` dan `/super-admin`, memblokir Admin dari `/super-admin` dan `/customer`, serta memblokir Super Admin dari `/customer`.

---

## 12. Mekanisme Pembuatan Akun Super Admin & Admin Toko

Dibuat dua command Artisan interaktif yang aman:
- `php artisan veloura:create-super-admin` (`backend/app/Console/Commands/CreateSuperAdminCommand.php`)
- `php artisan veloura:create-admin` (`backend/app/Console/Commands/CreateAdminCommand.php`)

Prosedur: meminta nama lengkap, email unik, nomor telepon opsional, password tersembunyi (`secret()`, min 8 karakter), konfirmasi password tersembunyi, dan konfirmasi akhir sebelum menyimpan hash Bcrypt ke tabel `users` tanpa mencetak password ke output/log. Tidak ada akun pengelola baru yang dibuat pada `db_twinslady_dev` tanpa persetujuan pengguna.

---

## 13. Status Penghapusan Demo Mode

- **Status:** **PASS**
- Dihapus dari mode operasional:
  - Panel `Mode Demo (Development Only)` & tombol `Customer`, `Admin`, `Super Admin` di `LoginScreen`
  - Metode `_loginDemoRole()` di `LoginScreen` dan `loginAsRole()` di `MockAuthRepository`
  - Panel `Kredensial Demo Cepat` & `_fillCredentials()` di `AdminLoginScreen`
  - Konstanta `demoCustomerEmail`, `demoAdminEmail`, `demoSuperAdminEmail`, `demoPassword` di `AppConstants`

---

## 14. Status Isolasi Data Dummy

- **Status:** **PASS**
- Untuk seluruh pengguna nyata (`user.isBackendSynced == true`):
  - `AddressNotifier`: mulai dari daftar kosong `[]` (tanpa alamat hardcoded `'Egi Rivaldi'`).
  - `WishlistNotifier`: mulai dari daftar kosong `[]` (tanpa auto-seed 2 produk).
  - `customerOrdersProvider`: mengembalikan `[]`; `CheckoutNotifier.submitOrder()` menolak eksekusi checkout pada `MockOrderRepository` dengan pesan jujur bahwa integrasi checkout backend belum aktif pada Phase 2.
  - `adminOrdersListProvider`, `adminIncomingPaymentsProvider`, `adminDashboardStatsProvider`: mengembalikan daftar kosong & statistik `0` (tanpa pesanan/omzet palsu).
  - `saDashboardStatsProvider`, `saPaymentsListProvider`: mengembalikan daftar kosong & statistik `0`.
  - `notification_provider.dart`: mengembalikan `[]` dan `0` unread count tanpa fallback `'usr_cust_01'` / `'usr_admin_01'` / `'usr_sa_01'`.

---

## 15. Status Forgot Password

- **Status:** **PARTIAL** (Backend & UI lengkap teruji; pengiriman email nyata menunggu konfigurasi SMTP)
- Endpoint `POST /api/v1/auth/forgot-password` dan `POST /api/v1/auth/reset-password` memakai Laravel Password Broker + `password_reset_tokens` (token hash terbatas waktu 60 menit & sekali pakai).
- Akun Google-only diarahkan ke pemulihan akun Google (`HTTP 422 google_account_recovery`).
- `ForgotPasswordScreen` menampilkan pesan jujur dari server sesuai status `mail_configured` dan tidak mengklaim email terkirim bila SMTP belum dikonfigurasi.

---

## 16. Hasil Composer Audit

- `composer validate --strict`: **PASS** (`./composer.json is valid`, exit 0)
- `composer check-platform-reqs`: **PASS** (PHP `8.4.28` + seluruh ekstensi `success`, exit 0)
- `composer audit`: **PASS** (`No security vulnerability advisories found`, 0 abandoned packages, exit 0)

---

## 17. Hasil Laravel Test

- **Perintah:** `php artisan test` pada database testing terisolasi `db_veloura_test`
- **Status:** **PASS (`34 passed`, `0 failed`, `203 assertions`)**
- **Rincian:**
  - `Tests\Unit\ExampleTest`: 1 passed
  - `Tests\Feature\ExampleTest`: 1 passed
  - `Tests\Feature\DatabaseSchemaCompatibilityTest`: 3 passed
  - `Tests\Feature\HealthAndSecurityTest`: 3 passed
  - `Tests\Feature\CatalogEndpointsTest`: 3 passed
  - `Tests\Feature\AuthAndRoleAuthorizationTest`: 13 passed (termasuk registrasi duplikat/weak password, akun nonaktif, portal separation, SPA stateful cookie session login/me/logout, rate limiting, expired Sanctum token)
  - `Tests\Feature\FirebaseAuthAndRecoveryTest`: 10 passed (verifikasi RS256 valid, non-duplikasi UID, token palsu/forged, token kedaluwarsa, token proyek lain, non-Google/unverified email, account linking `409` + bukti password, anti-takeover admin, profil immutable, forgot/reset single-use token, Artisan `veloura:create-super-admin` & `veloura:create-admin`)

---

## 18. Hasil Flutter Analyze dan Flutter Test

- **`flutter analyze --no-pub`:** **PASS (`No issues found!`, `5.9s`, exit 0)**
- **`flutter test --reporter expanded`:** **BLOCKED** (lingkungan terminal sesi ini memiliki `http_proxy=http://127.0.0.1:61908` dengan `NO_PROXY` kosong, menolak loopback WebSocket `flutter_tester` dengan `HTTP 403`). Seluruh file test yang terdampak (`test/auth_repository_test.dart`, `test/admin_login_test.dart`, `test/google_auth_test.dart`, `test/widget_test.dart`) telah diperbarui dan lulus analisis statis 0 issue; eksekusi manual di PowerShell lokal pengguna diperlukan untuk konfirmasi penuh.

---

## 19. Hasil Pengujian End-to-End Nyata & Panduan Uji Manual Pengguna

### Yang Sudah Terverifikasi Live oleh Agent
- `GET http://localhost:8000/sanctum/csrf-cookie` (dengan `Origin: http://localhost:8080`): **PASS** (`HTTP 204`, `Access-Control-Allow-Origin: http://localhost:8080`, `Access-Control-Allow-Credentials: true`, cookie `XSRF-TOKEN` & session `HttpOnly` terbit).
- Server Laravel 13 berjalan aktif pada `http://localhost:8000` (PHP `8.4.28`) dan MariaDB pada `127.0.0.1:3306`.

### Panduan Pengujian Manual End-to-End (Pengguna di Flutter Web)
1. **Pastikan backend & Flutter Web berjalan pada host yang selaras (`localhost`):**
   - Terminal 1 (Backend Laravel, PHP 8.4):
     ```powershell
     $env:Path = "C:\tools\php84;C:\ProgramData\ComposerSetup\bin;$env:Path"
     cd C:\xampp\htdocs\VELOURA\backend
     php artisan serve --host=localhost --port=8000
     ```
   - Terminal 2 (Flutter Web):
     ```powershell
     cd C:\xampp\htdocs\VELOURA
     flutter run -d web-server --web-port=8080 --web-hostname=localhost --dart-define=VELOURA_API_BASE_URL=http://localhost:8000/api/v1
     ```
2. **Skenario Customer (Manual & Google):**
   - Buka `http://localhost:8080`. Pastikan panel `Mode Demo` sudah tidak ada.
   - Klik **Daftar** -> buat akun uji baru (password min 8 karakter) -> pastikan masuk ke Beranda Customer dan cek tabel `db_twinslady_dev.users` (password tersimpan dalam format hash `$2y$...`, `role = customer`).
   - Buka tab **Profil** -> pastikan nama & email sesuai akun baru (bukan data dummy), coba **Edit Profil** dan simpan -> refresh browser (`F5`), pastikan sesi pulih otomatis via `/api/v1/auth/me` dan perubahan profil tetap tersimpan.
   - Klik **Keluar** -> coba akses langsung `http://localhost:8080/#/customer` -> pastikan otomatis dialihkan ke `/login`.
   - Klik **Lanjutkan dengan Google** -> pilih akun Google uji -> pastikan masuk ke Beranda Customer dan cek `db_twinslady_dev.users` memiliki `provider_uid` terisi & `auth_provider = google`.
   - Klik **Keluar** lalu login kembali dengan akun Google yang sama -> pastikan tidak membuat baris duplikat di `users`.
3. **Skenario Admin & Super Admin:**
   - Buat akun resmi secara interaktif:
     ```powershell
     $env:Path = "C:\tools\php84;C:\ProgramData\ComposerSetup\bin;$env:Path"
     cd C:\xampp\htdocs\VELOURA\backend
     php artisan veloura:create-super-admin
     php artisan veloura:create-admin
     ```
   - Klik **Masuk Admin** di halaman Login -> pastikan tidak ada `Kredensial Demo Cepat`.
   - Login dengan akun Admin -> pastikan masuk Dashboard Admin (statistik 0 / tidak ada transaksi dummy), coba buka `/super-admin` -> pastikan ditolak kembali ke `/admin`.
   - Logout -> login dengan akun Super Admin -> pastikan masuk Dashboard Super Admin -> logout.
4. **Jalankan Flutter Test di PowerShell Lokal:**
   ```powershell
   cd C:\xampp\htdocs\VELOURA
   flutter test --reporter expanded
   ```

---

## 20. Daftar File yang Diubah dan Dibuat

### Backend (Diubah)
- `backend/composer.json`, `backend/composer.lock`
- `backend/.env.example`
- `backend/config/auth.php`, `backend/config/cors.php`, `backend/config/sanctum.php`, `backend/config/services.php`
- `backend/app/Http/Kernel.php`, `backend/app/Http/Middleware/EnsureUserHasRole.php`, `backend/app/Exceptions/Handler.php`
- `backend/app/Providers/AppServiceProvider.php`, `backend/app/Models/User.php`
- `backend/app/Http/Controllers/Api/V1/AuthController.php`, `backend/routes/api.php`
- `backend/tests/Feature/AuthAndRoleAuthorizationTest.php`

### Backend (Baru)
- `backend/database/migrations/2026_12_09_000003_add_phase2_auth_columns_and_tables.php`
- `backend/app/Http/Middleware/EnsureAccountIsActive.php`
- `backend/app/Services/Auth/VerifiedFirebaseToken.php`
- `backend/app/Services/Auth/FirebaseVerificationException.php`
- `backend/app/Services/Auth/FirebaseTokenVerifier.php`
- `backend/app/Services/Auth/GooglePublicKeyFirebaseVerifier.php`
- `backend/app/Console/Commands/CreateSuperAdminCommand.php`
- `backend/app/Console/Commands/CreateAdminCommand.php`
- `backend/tests/Feature/FirebaseAuthAndRecoveryTest.php`

### Frontend & Test (Diubah)
- `lib/core/config/api_config.dart`, `lib/core/constants/app_constants.dart`, `lib/core/router/app_router.dart`, `lib/main.dart`
- `lib/data/models/user_model.dart`, `lib/data/repositories/auth_repository.dart`
- `lib/features/auth/auth_provider.dart`, `lib/features/auth/google_auth_service.dart`, `lib/features/auth/login_screen.dart`, `lib/features/auth/register_screen.dart`, `lib/features/auth/admin_login_screen.dart`, `lib/features/auth/splash_screen.dart`
- `lib/features/customer/edit_profile_screen.dart`, `lib/features/admin/admin_profile_page.dart`, `lib/features/super_admin/sa_profile_page.dart`
- `lib/features/customer/providers/address_provider.dart`, `lib/features/customer/providers/wishlist_provider.dart`, `lib/features/customer/providers/order_provider.dart`
- `lib/features/admin/providers/admin_order_provider.dart`, `lib/features/super_admin/providers/sa_order_provider.dart`, `lib/features/notifications/providers/notification_provider.dart`
- `test/admin_login_test.dart`, `test/auth_repository_test.dart`, `test/google_auth_test.dart`, `test/widget_test.dart`

### Frontend & Dokumentasi (Baru)
- `lib/core/network/http_client_factory.dart`, `lib/core/network/http_client_factory_io.dart`, `lib/core/network/http_client_factory_web.dart`, `lib/core/network/api_client.dart`
- `lib/data/repositories/api_auth_repository.dart`
- `lib/features/auth/forgot_password_screen.dart`
- `docs/finalization/04_real_authentication_report.md`

---

## 21. Konfigurasi Manual yang Dibutuhkan Pengguna

1. **Tambahkan `SANCTUM_STATEFUL_DOMAINS`, `CORS_ALLOWED_ORIGINS`, dan `FIREBASE_PROJECT_ID` pada `backend/.env` lokal** (selaras dengan `backend/.env.example`) bila ingin menyesuaikan domain/port selain default `localhost:8080`.
2. **Buat Akun Pengelola Resmi:** Jalankan `php artisan veloura:create-super-admin` dan `php artisan veloura:create-admin`, lalu putuskan penonaktifan 7 akun seed/test lama di `db_twinslady_dev.users`.
3. **Konfigurasi SMTP Email (untuk Forgot Password nyata):** Atur `MAIL_MAILER=smtp`, `MAIL_HOST`, `MAIL_PORT`, `MAIL_USERNAME`, `MAIL_PASSWORD`, dan `MAIL_FROM_ADDRESS` di `backend/.env` bila ingin mengirim email reset nyata.
4. **Opsional Firebase Service Account (untuk Revocation Check sisi Firebase):** Bila memerlukan pemeriksaan revocation token real-time di sisi Firebase Admin API, unduh file Service Account JSON dari Firebase Console, simpan di luar `public/` dan di luar Git (`*firebase-adminsdk*.json` sudah gitignored), dan konfigurasikan path-nya lewat environment variable.
5. **Jalankan `flutter test --reporter expanded` & Pengujian E2E Browser Nyata** pada mesin lokal sesuai panduan pada Bagian 19.

---

## 22. Status Kesiapan Phase 3

- **Status Kesiapan Phase 3:** **PARTIAL (Siap secara Kode & Backend Tests; Lengkapi Uji Manual E2E Browser & `flutter test` Lokal Sebelum Memulai Phase 3)**
- Fondasi autentikasi nyata, sesi SPA cookie/CSRF + token Sanctum, RBAC 3 role, verifikasi RS256 Firebase ID Token, provisioning Super Admin/Admin, penghapusan Mode Demo, dan isolasi data dummy seluruhnya telah selesai dan terverifikasi pada backend (34/34 PHPUnit tests) serta analisis statis Flutter (0 issues).
- Sesuai instruksi, pengerjaan **berhenti di akhir Phase 2** dan tidak melanjutkan ke Phase 3 maupun integrasi Midtrans.
