# VELOURA - PHASE 5 HOTFIX REPORT: MIDTRANS QRIS IMAGE & TIMEZONE

Tanggal: 9 Desember 2026  
Workspace: `C:\xampp\htdocs\VELOURA`  
Branch: `phase-5-midtrans-payment-gateway`  
Lingkungan: **Midtrans Core API Sandbox ONLY**

---

## 1. Ringkasan Masalah

Pada uji live Midtrans Sandbox lokal (invoice `VLR-20261209-000001`, nominal `Rp 40.000`, acquirer `gopay`), muncul dua masalah:

1. **Gambar QRIS gagal ditampilkan** dengan error `403 qr_host_not_allowed`:
   `"URL gambar QRIS tidak berasal dari host Midtrans yang diizinkan."`
2. **Pergeseran Timezone +7 Jam** pada tampilan batas waktu QRIS:
   - Batas waktu QRIS tampil `09/12/2026 21:15`, padahal transaksi dibuat sekitar pukul `13:46 WIB` dan seharusnya kedaluwarsa pukul `14:15 WIB` (~30 menit).

---

## 2. Root Cause Analysis (Berdasarkan Bukti Transaksi Aktual)

Inspeksi read-only terhadap database `db_twinslady_dev` untuk invoice `VLR-20261209-000001` (`id_order = 1`, `id_payment = 1`, `external_order_id = VLRP-1-A1-NAP1ZZ`) menemukan dua akar masalah persis:

### A. Root Cause Error Host QRIS
- **Lokasi error**: `backend/app/Services/Payment/MidtransClient.php` (`fetchQrImage`) memvalidasi hostname terhadap `config('midtrans.allowed_qr_hosts')` di `backend/config/midtrans.php`.
- **Fakta transaksi aktual**: Midtrans Core API Sandbox untuk action `generate-qr-code-v2` (GoPay QRIS) mengembalikan URL dengan rincian tersanitasi:
  - Scheme: `https`
  - Hostname aktual: **`merchants-app.sbx.midtrans.com`**
  - Port: default (`443`)
  - Pola path: `/v4/qris/gopay/<TOKEN>/qr-code`
  - Query string: tidak ada
- **Konfigurasi allowlist sebelumnya**: `["api.sandbox.midtrans.com", "api.midtrans.com", "app.sandbox.midtrans.com", "simulator.sandbox.midtrans.com"]`.
- **Penyebab**: Host resmi Midtrans Sandbox QRIS v4 `merchants-app.sbx.midtrans.com` belum terdaftar di allowlist, sementara domain Production `api.midtrans.com` justru sempat masuk dalam daftar Sandbox.

### B. Root Cause Pergeseran Timezone (+7 Jam)
- **Konfigurasi backend**: `config('app.timezone') = 'UTC'`. Seluruh kolom timestamp internal Laravel & MariaDB disimpan dalam **UTC**:
  - `orders.order_date`: `2026-12-09 06:46:50` (UTC = `13:46:50 WIB`)
  - `orders.reservation_expires_at`: `2026-12-09 07:16:50` (UTC = `14:16:50 WIB`)
  - `payments.last_status_checked_at`: `2026-12-09 06:49:43` (UTC = `13:49:43 WIB`)
- **Kontrak Midtrans Core API**: Field `transaction_time`, `expiry_time`, dan `settlement_time` dari Midtrans berformat `YYYY-MM-DD HH:mm:ss` dalam **GMT+7 (`Asia/Jakarta`) tanpa offset timezone**.
- **Penyebab**: `PaymentService::parseMidtransTime()` sebelumnya hanya memanggil `Carbon::parse($raw)` tanpa timezone sumber. Akibatnya:
  1. Midtrans mengembalikan `expiry_time = "2026-12-09 14:15:56"` (GMT+7 / WIB).
  2. `Carbon::parse()` menafsirkannya sebagai `2026-12-09 14:15:56 UTC` (`+00:00`).
  3. `PaymentResource` menserialisasikannya sebagai `2026-12-09T14:15:56+00:00`.
  4. Flutter melakukan `.toLocal()` (WIB / UTC+7) sehingga tampil **`09/12/2026 21:15`** (tergeser +7 jam, bukan `14:15 WIB`).

---

## 3. Perbaikan yang Diterapkan

### A. Perbaikan Allowlist, Validasi Path, & Proxy Gambar QRIS
1. **`backend/config/midtrans.php`**:
   - Menetapkan `allowed_qr_hosts` secara ketat hanya untuk host Sandbox resmi terverifikasi:
     - `api.sandbox.midtrans.com` (action `generate-qr-code` & `generate-qr-code-v2` path `/v2/qris/.../qr-code`)
     - `merchants-app.sbx.midtrans.com` (action `generate-qr-code-v2` path `/v4/qris/gopay/.../qr-code`)
   - Menghapus domain Production `api.midtrans.com` dari allowlist Sandbox.
2. **`backend/app/Services/Payment/MidtransClient.php`**:
   - Menambahkan `assertAllowedQrUrl()` yang menegakkan:
     - Skema wajib `https`.
     - Port wajib default atau `443`.
     - Menolak `userinfo` dalam URL (`user@host`).
     - Exact hostname match terhadap `allowed_qr_hosts` (tanpa wildcard, menolak `localhost`, `127.0.0.1`, dan IP privat).
     - Validasi pola path QRIS Midtrans (`#^/(?:v2|v4)/qris/(?:[a-z0-9_-]+/)*[A-Za-z0-9._-]+/qr-code$#`) dan menolak path traversal (`..`).
   - Mempertahankan `allow_redirects => false` dan secara eksplisit menolak respons `3xx` (`502 qr_redirect_blocked`).
   - Mempertahankan verifikasi TLS penuh (tanpa `withoutVerifying()` / `verify => false`) dan tidak pernah mengirim `Server Key` ke endpoint gambar.
   - Menambahkan validasi **magic bytes** biner gambar (`PNG`, `JPEG`, `WebP`) agar respons non-gambar dengan `Content-Type` palsu ditolak (`502 qr_invalid_image_content`).

### B. Perbaikan Timezone & Pemulihan Payment Existing
1. **`backend/app/Services/Payment/PaymentService.php`**:
   - Memperbaiki `parseMidtransTime(string $raw)`: jika string tidak memiliki offset eksplisit, diparse menggunakan timezone `Asia/Jakarta` (GMT+7 sesuai kontrak Midtrans) lalu dikonversi ke **UTC** (`->utc()`). Jika memiliki offset eksplisit, diparse dengan offset aslinya lalu dikonversi ke UTC.
   - Memformat `custom_expiry.order_time` ke `Asia/Jakarta` dengan offset eksplisit (`Y-m-d H:i:s O`, mis. `+0700`).
   - Pada `applyAuthoritativeGatewayStatus()` untuk status `pending`, menyinkronkan `expired_at` dari field otoritatif `expiry_time` milik Midtrans menggunakan `parseMidtransTime()`.
2. **`backend/app/Http/Resources/Api/V1/PaymentResource.php`**:
   - Memastikan seluruh timestamp diserialisasi secara eksplisit dalam UTC ISO 8601 (`->copy()->utc()->toIso8601String()`).
3. **`lib/features/customer/payment_instruction_screen.dart`**:
   - Menampilkan waktu secara eksplisit dalam WIB (`UTC+7` dari UTC ISO 8601) dengan label `WIB` tanpa risiko double conversion.
4. **Pemulihan Transaksi Existing `VLR-20261209-000001` (`Payment #1`, `VLRP-1-A1-NAP1ZZ`)**:
   - Tidak dibuat charge baru dan tidak ada duplikasi invoice/payment/reservasi.
   - Validasi `MidtransClient::assertAllowedQrUrl()` terhadap URL `Payment #1` menghasilkan **`PASS`**.
   - Saat polling otomatis memanggil `POST /api/v1/orders/1/payment/refresh`, `payments.expired_at` pada `db_twinslady_dev` otomatis tersinkronkan dari respons otoritatif Midtrans menjadi **`2026-12-09 07:15:56` (UTC = `14:15:56 WIB`)** tanpa hardcode `-7 jam`.

### C. Kesiapan Midtrans Sandbox Simulator
- `PaymentResource` mengekspos `sandbox_qr_simulator_url` (URL gambar QRIS Midtrans asli, bukan URL proxy `localhost`) **khusus saat `is_sandbox === true`** (selalu `null` di mode Production, tanpa mengekspos `Server Key` atau `Signature Secret Key`).
- `GatewayPaymentModel` dan `PaymentInstructionScreen` menambahkan tombol **"Salin URL QRIS untuk Midtrans Simulator"** khusus mode Sandbox agar pengguna dapat menempelkannya langsung ke https://simulator.sandbox.midtrans.com/openapi/qris/index.

---

## 4. Daftar File yang Diubah

- `backend/config/midtrans.php`
- `backend/app/Services/Payment/MidtransClient.php`
- `backend/app/Services/Payment/PaymentService.php`
- `backend/app/Http/Resources/Api/V1/PaymentResource.php`
- `backend/tests/Feature/MidtransPaymentGatewayPhase5Test.php`
- `lib/data/models/gateway_payment_model.dart`
- `lib/features/customer/payment_instruction_screen.dart`
- `docs/finalization/07b_midtrans_qris_hotfix_report.md`

---

## 5. Hasil Regression Testing & Verifikasi

| Pemeriksaan | Status | Hasil Aktual |
| :--- | :--- | :--- |
| Validasi URL `Payment #1` (`VLR-20261209-000001`) | **PASS** | `QR_URL_ALLOWLIST_CHECK: PASS`, `expired_at` tersinkron menjadi `2026-12-09 07:15:56` UTC (`14:15:56 WIB`) |
| `php artisan config:clear` | **PASS** | Configuration cache cleared |
| `php artisan test` (isolated `db_veloura_test`) | **PASS** | **68 passed** (63 existing + 5 hotfix regression tests), 0 failed |
| `composer audit` | **PASS** | `No security vulnerability advisories found.` |
| `flutter analyze --no-pub` | **PASS** | `No issues found! (ran in 21.6s)` |
| `flutter test --reporter expanded` (Agent shell) | **BLOCKED** | Proxy loopback Agent (`WebSocketException HTTP 403`), jalankan lokal di PowerShell |
| Tampilan visual QRIS & Settlement di Browser + Simulator | **DEFERRED (Menunggu Uji Manual Pengguna)** | Memerlukan reload Flutter Web & aksi di Midtrans Sandbox Simulator oleh pengguna |

### Cakupan 5 Regression Tests Baru
1. `test_qr_proxy_accepts_sandbox_v4_merchants_app_and_v2_generate_qr_code`: Menguji `generate-qr-code-v2` (`merchants-app.sbx.midtrans.com/v4/qris/gopay/.../qr-code`), `generate-qr-code` (`api.sandbox.midtrans.com/v2/qris/.../qr-code`), serta memastikan `sandbox_qr_simulator_url` bernilai `null` pada mode Production.
2. `test_qr_proxy_blocks_invalid_hosts_http_private_network_ports_and_paths`: Menolak host Production (`api.midtrans.com`) pada mode Sandbox, host eksternal tak sah, `http://`, `localhost`, `127.0.0.1`, `192.168.1.10`, port non-443, userinfo spoofing, dan path traversal.
3. `test_qr_proxy_blocks_redirects_and_invalid_image_content`: Menolak `302` redirect (`qr_redirect_blocked`) dan konten non-gambar dengan `Content-Type: image/png` palsu (`qr_invalid_image_content`).
4. `test_existing_pending_qris_is_recovered_without_creating_new_charge`: Memastikan pemulihan QRIS dan refresh status tidak membuat charge ganda.
5. `test_midtrans_gmt7_timestamps_convert_to_utc_without_double_shift_and_preserve_expiration`: Memastikan `expiry_time` dan `settlement_time` GMT+7 Midtrans dikonversi akurat ke UTC tanpa double shift.

---

## 6. Langkah Pengujian Manual Pengguna

1. Pada jendela PowerShell backend Laravel, pastikan cache config bersih (jika sebelumnya memakai config cache, jalankan `php artisan config:clear` dan restart `php artisan serve --host=localhost --port=8000` bila perlu).
2. Reload (Hot Restart / refresh browser) aplikasi Flutter Web pada `http://localhost:8080`.
3. Buka kembali halaman pembayaran untuk invoice `VLR-20261209-000001` (atau tekan **"Muat Ulang QR"** / **"Cek Status Pembayaran"**):
   - Jika masih sebelum `14:15 WIB` dan status masih `pending`, gambar QRIS akan tampil langsung tanpa membuat charge baru, dan batas waktu QRIS akan tampil **`09/12/2026 14:15 WIB`**.
   - Jika sudah melewati `14:15 WIB`, transaksi akan otomatis direkonsiliasi sebagai `Kedaluwarsa` dan reservasi stok dilepaskan aman; silakan buat pesanan uji baru.
4. Klik tombol **"Salin URL QRIS untuk Midtrans Simulator"**.
5. Buka https://simulator.sandbox.midtrans.com/openapi/qris/index, tempel URL QRIS tersebut, klik **Scan QR**, dan selesaikan simulasi pembayaran hingga **Settlement**.
6. Kembali ke tab VELOURA (tunggu 12 detik atau tekan **"Cek Status Pembayaran"**) dan pastikan pesanan berubah menjadi **Lunas / Diproses** serta stok berkurang tepat satu kali.
7. Jalankan juga `flutter test --reporter expanded` melalui Windows PowerShell lokal Anda.
