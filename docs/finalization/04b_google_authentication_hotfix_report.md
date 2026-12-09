# VELOURA — PHASE 2 HOTFIX REPORT: FIREBASE GOOGLE AUTHENTICATION

**Proyek:** VELOURA (E-Commerce Fashion Click & Collect)  
**Workspace:** `c:\xampp\htdocs\VELOURA`  
**Branch:** `phase-2-real-authentication`  
**Tanggal Pelaksanaan:** 9 Desember 2026  
**Status Keseluruhan Hotfix:** **PARTIAL** (Root cause teridentifikasi 100%, bentrok proses port `8000` dibersihkan, perbaikan CA bundle & logging tersanitasi selesai, pengambilan sertifikat publik Google nyata via `GooglePublicKeyFirebaseVerifier` & server PowerShell `PID 30808` **PASS**, 38/38 Laravel PHPUnit tests **PASS**, `composer audit` **PASS**, `flutter analyze` **PASS**; pengujian login akun Google nyata melalui popup browser & `flutter test` lokal menunggu eksekusi manual pengguna)

---

## 1. Root Cause Berdasarkan Bukti

Ditemukan **tiga faktor berantai** yang menyebabkan pesan `"Tidak dapat menghubungi layanan verifikasi kunci publik Google saat ini."` terus muncul meskipun PHP cURL di Windows PowerShell pengguna berhasil (`HTTP 200`, `cURL Error 0`):

1. **Bentrok Port `8000` Dual-Stack (IPv6 `[::1]:8000` vs IPv4 `127.0.0.1:8000`):**
   - Pemeriksaan `Get-NetTCPConnection -LocalPort 8000` menemukan **dua proses `php.exe` berjalan bersamaan** pada port `8000`:
     - **`PID 27044`** (`[::1]:8000`, IPv6): daemon background `task-1228` dari sesi Agent sebelumnya (`php artisan serve --host=localhost --port=8000`) yang mewarisi proxy lokal sesi Agent (`HTTP_PROXY`/`HTTPS_PROXY = http://127.0.0.1:<port>` + `CURL_CA_BUNDLE=...\proxy_cert_*.pem`).
     - **`PID 30808`** (`127.0.0.1:8000`, IPv4): server Laravel bersih yang dijalankan pengguna dari Windows PowerShell (`php artisan serve`).
   - Log `task-1228.log` membuktikan seluruh request browser pengguna pada pukul `11:11` dan `11:16` (`/sanctum/csrf-cookie` dan `/api/v1/auth/firebase`) **masuk ke `PID 27044` (`[::1]:8000`)** karena browser memprioritaskan IPv6 `::1` untuk host `localhost`, sehingga server PowerShell bersih (`PID 30808`) tidak pernah menerima request tersebut.
2. **Konflik CA Bundle di Dalam Proses Terdampak Proxy (`cURL error 60`):**
   - Di dalam proses sesi Agent (`PID 27044`), `php.ini` menetapkan `curl.cainfo = C:\tools\php84\cacert.pem` (CA publik Mozilla), sementara traffic HTTPS dialihkan melalui proxy lokal sesi Agent yang menandatangani koneksi menggunakan CA sementara (`ENV[CURL_CA_BUNDLE]`). Akibatnya Guzzle/cURL gagal memverifikasi rantai sertifikat dengan `cURL error 60`.
3. **Silent Catch Tanpa Logging Tersanitasi:**
   - `GooglePublicKeyFirebaseVerifier::loadCertificates()` sebelumnya menangkap `Throwable $e` dan langsung melempar `FirebaseVerificationException('certs_fetch_failed', ..., 503)` tanpa mencatat detail exception tersanitasi ke `backend/storage/logs/laravel.log`.

---

## 2. Exception Asli yang Telah Disanitasi

Tertangkap langsung saat mereproduksi request melalui `Illuminate\Support\Facades\Http` pada lingkungan terdampak proxy sesi Agent:

- **Exception Class:** `Illuminate\Http\Client\ConnectionException`
- **Previous Exception:** `GuzzleHttp\Exception\RequestException`
- **Pesan Tersanitasi:**
  `cURL error 60: SSL certificate OpenSSL verify result: unable to get local issuer certificate (20) for https://www.googleapis.com/robot/v1/metadata/x509/securetoken@system.gserviceaccount.com`
- **Lokasi Catch:** `backend/app/Services/Auth/GooglePublicKeyFirebaseVerifier.php` -> `loadCertificates()` -> mengembalikan HTTP `503` dengan `code: "certs_fetch_failed"` dan pesan `"Tidak dapat menghubungi layanan verifikasi kunci publik Google saat ini."`.

*(Tidak ada Firebase ID Token, cookie sesi, password, maupun credential yang dicetak pada log atau laporan ini.)*

---

## 3. Hasil Pengujian PHP cURL

| Lingkungan Pengujian | Target Endpoint | Hasil | Catatan |
| :--- | :--- | :---: | :--- |
| Windows PowerShell pengguna (terverifikasi sebelum hotfix) | `https://www.googleapis.com/robot/v1/metadata/x509/securetoken@system.gserviceaccount.com` | **PASS** (`HTTP 200`, `cURL Error 0`) | Tanpa intercepting proxy; `C:\tools\php84\cacert.pem` memverifikasi sertifikat Google secara langsung. |
| Terminal sesi Agent (sebelum perbaikan `resolveTlsVerifyOption`) | Endpoint sama | **FAIL** (`HTTP 0`, `cURL errno 60`) | Terpengaruh `HTTPS_PROXY` sesi Agent sementara `php.ini` menunjuk `cacert.pem`. |

---

## 4. Hasil Pengujian Laravel HTTP Client & Guzzle

| Metode Pengujian (Di Terminal Sesi Agent) | Sebelum Perbaikan | Sesudah Perbaikan (`resolveTlsVerifyOption`) |
| :--- | :--- | :--- |
| `Http::timeout(10)->get(GOOGLE_CERTS_URL)` default | **FAIL** (`ConnectionException`, `cURL error 60`) | Tetap menghormati TLS verification penuh (`verify => $caBundle` saat dipanggil melalui verifier) |
| `new GuzzleHttp\Client(['verify' => 'C:\tools\php84\cacert.pem'])` di dalam sesi proxy | **FAIL** (`cURL error 60` karena CA proxy tidak ada di `cacert.pem`) | Normal di luar proxy (lihat hasil probe `PID 30808`) |
| `GooglePublicKeyFirebaseVerifier::loadCertificates(true)` (Laravel HTTP Client + `resolveTlsVerifyOption()`) | **FAIL** (`503 certs_fetch_failed`) | **PASS** (`CERTS_COUNT=2`, `KIDS=904b0f91be6eb0867dabbaab587dfc2e33f00a24,81805e76fd5fa2fd91c2bb39e4b7ef05469bddce`) |

---

## 5. Hasil Pengujian Public Key Verifier (Live Server & Isolated Tests)

1. **Live Fetch via `GooglePublicKeyFirebaseVerifier::loadCertificates(true)`:** **PASS** — mengambil 2 sertifikat X.509 aktif resmi dari Google (`904b0f91be6eb0867dabbaab587dfc2e33f00a24` dan `81805e76fd5fa2fd91c2bb39e4b7ef05469bddce`) dengan verifikasi TLS penuh aktif (`verify => <readable CA bundle>`).
2. **Live Probe ke Server PowerShell Pengguna (`PID 30808`, `http://127.0.0.1:8000/api/v1/auth/firebase`):** **PASS** — setelah `PID 27044` (`task-1228`) dihentikan, pengiriman probe JWT RS256 ber-`kid` non-eksisten ke `PID 30808` menghasilkan:
   `HTTP 401 | {"success":false,"code":"unknown_signing_key","message":"Kunci publik penandatanganan token Google tidak dikenali."}`
   Hasil ini membuktikan server PowerShell pengguna berhasil mengunduh dan mem-parse daftar public key Google secara nyata via HTTPS (`C:\tools\php84\cacert.pem`), tidak lagi gagal di `503 certs_fetch_failed`.

---

## 6. Status SSL dan Proxy

- **Verifikasi TLS & Hostname:** **100% AKTIF (PASS)**. Tidak ada `Http::withoutVerifying()`, `verify => false`, atau `CURLOPT_SSL_VERIFYPEER => false` di seluruh codebase.
- **Konfigurasi PHP Aktif:** `PHP_BINARY = C:\tools\php84\php.exe` (`8.4.28`), `INI = C:\tools\php84\php.ini`, `curl.cainfo = C:\tools\php84\cacert.pem`, `openssl.cafile = C:\tools\php84\cacert.pem` (file ada dan dapat dibaca).
- **Port `8000`:** Daemon `task-1228` (`PID 27044`) telah dihentikan secara permanen dan tidak dijalankan ulang di dalam sesi Agent. Kini hanya tersisa 1 proses pada port `8000`, yakni `PID 30808` (`127.0.0.1:8000`) milik PowerShell bersih pengguna.
- **Konfigurasi Proxy:** Tidak ada perubahan kebijakan keamanan jaringan global; resolver CA bundle pada verifier hanya menghormati path CA yang dapat dibaca dari `FIREBASE_CA_BUNDLE`, `CURL_CA_BUNDLE`/`SSL_CERT_FILE`, `curl.cainfo`/`openssl.cafile`, atau CA sistem (`verify => true`).

---

## 7. File yang Diubah

1. `backend/config/services.php` — menambahkan konfigurasi opsional berbasis environment `firebase.ca_bundle` (`FIREBASE_CA_BUNDLE`) dan `firebase.http_timeout` (`FIREBASE_HTTP_TIMEOUT`, default `10` detik).
2. `backend/.env.example` — mendokumentasikan `FIREBASE_CA_BUNDLE=` (opsional, kosongkan di Production) dan `FIREBASE_HTTP_TIMEOUT=10`.
3. `backend/app/Services/Auth/GooglePublicKeyFirebaseVerifier.php` — menambahkan `resolveTlsVerifyOption()` (fail-closed jika CA eksplisit tidak dapat dibaca, tidak pernah `verify => false`), validasi format PEM setiap sertifikat sebelum caching, `Cache-Control: max-age` + rotasi kunci terkontrol, serta logging tersanitasi (`Log::error` / `Log::warning`) tanpa token atau credential.
4. `lib/core/network/api_client.dart` — memastikan pesan exception internal server `5xx` tanpa `code` aplikasi eksplisit tidak pernah dibocorkan ke Customer.
5. `backend/tests/Feature/FirebaseAuthAndRecoveryTest.php` — menambahkan 4 regression tests untuk kegagalan koneksi, respons non-2xx/malformed, caching + rotasi `kid`, serta fail-closed CA bundle.
6. `docs/finalization/04b_google_authentication_hotfix_report.md` — laporan hotfix ini.

---

## 8. Perbaikan yang Diterapkan

1. Menghentikan proses daemon lama sesi Agent (`task-1228` / `PID 27044` di `[::1]:8000`) yang membajak request `http://localhost:8000` dengan environment proxy sesi Agent.
2. Menerapkan resolusi CA bundle berjenjang dan aman (`FIREBASE_CA_BUNDLE` -> `CURL_CA_BUNDLE`/`SSL_CERT_FILE` -> `curl.cainfo`/`openssl.cafile` -> `true`) tanpa hardcode path Windows sebagai syarat Production dan tanpa pernah melemahkan verifikasi TLS.
3. Menambahkan validasi PEM sebelum menyimpan public key Google ke cache agar respons kosong/rusak tidak pernah ter-cache.
4. Menambahkan logging tersanitasi ke `laravel.log` untuk kegagalan koneksi/respons Google certs tanpa mencetak token, cookie, atau credential.
5. Memperkuat `ApiClient` Flutter agar error internal server `5xx` mentah selalu dikonversi ke pesan aman Bahasa Indonesia.

---

## 9. Hasil Laravel Test & Composer Audit

- **`composer audit`:** **PASS** (`No security vulnerability advisories found`, exit 0).
- **`php artisan test` (pada `db_veloura_test`):** **PASS (`38 passed`, `0 failed`, `218 assertions`, durasi `29.89s`)** — mencakup seluruh 34 test sebelumnya ditambah 4 regression tests baru:
  - `firebase verifier handles google certs connection failure gracefully`
  - `firebase verifier rejects non 200 and malformed google certs response`
  - `firebase verifier caches public keys and refreshes on key rotation`
  - `firebase verifier fails closed when configured ca bundle is unreadable`

---

## 10. Hasil Flutter Analyze

- **Perintah:** `flutter analyze --no-pub`
- **Status:** **PASS (`No issues found!`, `31.6s`, exit 0)**

---

## 11. Hasil Flutter Test

- **Status:** **BLOCKED** (pada terminal sesi Agent ini)
- **Penyebab:** Proxy sesi terminal Agent (`http_proxy=http://127.0.0.1:61892` dengan `NO_PROXY` kosong) menolak koneksi loopback WebSocket internal `flutter_tester` (`HTTP 403`). Pengujian `flutter test --reporter expanded` harus dijalankan langsung oleh pengguna di Windows PowerShell lokal.

---

## 12. Status Pengujian Google Authentication Nyata

- **Status:** **PARTIAL (Menunggu Pengujian Interaktif Pengguna di Browser)**
- Pengambilan kunci publik Google nyata melalui server PowerShell pengguna (`PID 30808`) dan `GooglePublicKeyFirebaseVerifier` telah **terverifikasi lulus**, dan seluruh logika verifikasi RS256 + penyimpanan MariaDB + Sanctum session telah lulus 38 automated tests.
- Namun, eksekusi klik tombol **Lanjutkan dengan Google** / **Daftar dengan Google** dengan akun Google pribadi/uji nyata di Chrome (`http://localhost:8080`) memerlukan interaksi login pengguna dan **belum diklaim PASS** sebelum pengguna mengujinya langsung.

---

## 13. Tindakan Manual yang Masih Dibutuhkan

1. **Verifikasi Hanya 1 Server Backend Aktif di Port `8000` (PowerShell Lokal):**
   ```powershell
   Get-NetTCPConnection -LocalPort 8000 -ErrorAction SilentlyContinue | Format-Table LocalAddress, LocalPort, State, OwningProcess
   ```
   Pastikan hanya ada 1 proses `php.exe` milik PowerShell lokal Anda (bukan proses ganda). Disarankan me-restart `php artisan serve` sekali di PowerShell lokal agar membaca konfigurasi terbaru `config/services.php` dan `GooglePublicKeyFirebaseVerifier.php`:
   ```powershell
   $env:Path = "C:\tools\php84;C:\ProgramData\ComposerSetup\bin;$env:Path"
   cd C:\xampp\htdocs\VELOURA\backend
   php artisan config:clear
   php artisan serve --host=localhost --port=8000
   ```
2. **Uji Nyata Google Login & Register di Flutter Web (`http://localhost:8080`):**
   - Buka `http://localhost:8080` (jika belum berjalan, jalankan `flutter run -d web-server --web-port=8080 --web-hostname=localhost --dart-define=VELOURA_API_BASE_URL=http://localhost:8000/api/v1`).
   - Klik **Lanjutkan dengan Google** (atau **Daftar dengan Google**), pilih akun Google uji.
   - Verifikasi:
     - Masuk ke Beranda Customer tanpa error `503`.
     - Cek `db_twinslady_dev.users`: baris akun baru tercatat dengan `role = customer`, `auth_provider = google`, dan `provider_uid` unik terisi.
     - Refresh browser (`F5`): sesi tetap aktif melalui `/api/v1/auth/me`.
     - Klik **Keluar**, lalu login Google ulang dengan akun yang sama: tidak membuat baris duplikat pada `users`.
3. **Jalankan Flutter Test di Windows PowerShell Lokal:**
   ```powershell
   cd C:\xampp\htdocs\VELOURA
   flutter test --reporter expanded
   ```
