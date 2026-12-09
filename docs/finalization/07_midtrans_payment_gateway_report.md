# VELOURA FINALIZATION - PHASE 5: REAL MIDTRANS CORE API QRIS PAYMENT GATEWAY REPORT

Tanggal: 9 Desember 2026  
Workspace: `C:\xampp\htdocs\VELOURA`  
Branch: `phase-5-midtrans-payment-gateway` (dari checkpoint Phase 4 `8d37235`)  
Lingkungan: **Midtrans Core API Sandbox ONLY** (Dynamic QRIS, Initial Acquirer: `gopay`)

---

## 1. Status Audit Phase 1 sampai Phase 4

Status: **PASS**

- Phase 1 & 1B: PHP 8.4.28 (`C:\tools\php84\php.exe`), Composer 2.11.3, Laravel 13.46.0, Sanctum 4.5.0, MariaDB 10.4.32 lokal (`127.0.0.1:3306`), 0 Composer security advisories.
- Phase 2: Real Authentication (email/password + Firebase Google Auth `veloura-13191` + Sanctum SPA stateful session + CSRF + RBAC 3 role).
- Phase 3: Real Product, Category, Image Upload, Variant & Inventory Management (`stock_adjustments`, `lockForUpdate`, `expected_stock`).
- Phase 4: Real Customer Wishlist, Cart, Server-Side Price Checkout, Invoice `VLR-...`, Atomic Stock Reservation (`OrderReservationService`), Idempotency, Race Condition Test (2 koneksi DB independen), `PaymentGatewayInterface`, QRIS `admin_fee = 0`, tanpa QRIS/bukti bayar dummy.
- Git checkpoint lokal dibuat pada branch `phase-5-midtrans-payment-gateway` dari commit `8d37235`. Tidak ada force push dan tidak ada push otomatis ke GitHub.

---

## 2. Status Konfigurasi Aman Midtrans Sandbox

Status: **PASS**

- File `backend/.env` dipastikan tidak dilacak Git (`backend/.gitignore:6:.env`) dan tidak ikut masuk ke build Flutter Web.
- Kredensial diverifikasi kehadirannya tanpa pernah mencetak nilainya ke terminal, log, response API, atau laporan:
  - `MIDTRANS_ENABLED=false` (dipertahankan `false` sampai pengguna mengaktifkannya untuk uji Sandbox manual)
  - `MIDTRANS_IS_PRODUCTION=false` (Sandbox enforced)
  - `MIDTRANS_MERCHANT_ID`: `PRESENT`
  - `MIDTRANS_SERVER_KEY`: `PRESENT`
  - `MIDTRANS_SIGNATURE_SECRET_KEY`: `PRESENT`
- Konfigurasi terpusat dibuat di `backend/config/midtrans.php` dengan proteksi Sandbox-only (`force_sandbox_only = true`, menolak konfigurasi Production di Phase 5).
- Placeholder kosong yang aman ditambahkan ke `backend/.env.example`:
  - `MIDTRANS_ENABLED=false`
  - `MIDTRANS_IS_PRODUCTION=false`
  - `MIDTRANS_MERCHANT_ID=`
  - `MIDTRANS_SERVER_KEY=`
  - `MIDTRANS_SIGNATURE_SECRET_KEY=`
  - `MIDTRANS_ACQUIRER=gopay`
  - `MIDTRANS_CONNECT_TIMEOUT=5`
  - `MIDTRANS_REQUEST_TIMEOUT=15`
  - `MIDTRANS_PAYMENT_EXPIRY_MINUTES=30`
  - `MIDTRANS_CA_BUNDLE=`
- Tidak ada kredensial Midtrans yang disimpan di source code Flutter, JavaScript, maupun Git.

---

## 3. Arsitektur Midtrans Core API Client & Gateway

Status: **PASS**

Implementasi menggunakan **Laravel HTTP Client** yang teraudit dan kompatibel penuh dengan PHP 8.4 + Laravel 13 (tanpa menambah dependency rentan):

- `backend/app/Services/Payment/MidtransException.php`: Sanitized exception yang tidak pernah membocorkan `Server Key`, `Signature Secret Key`, atau raw `Authorization` header.
- `backend/app/Services/Payment/MidtransClient.php`:
  - Base URL terkunci ke `https://api.sandbox.midtrans.com` (Sandbox-only).
  - HTTP Basic Auth dengan `MIDTRANS_SERVER_KEY` sebagai username dan password kosong.
  - Endpoint: `POST /v2/charge`, `GET /v2/{order_id}/status`, `POST /v2/{order_id}/cancel`, `POST /v2/{order_id}/expire`.
  - Memisahkan evaluasi HTTP status dan Midtrans JSON `status_code`.
  - Timeout terkonfigurasi (`connect_timeout`, `request_timeout`).
  - Retry terkontrol hanya untuk operasi read-only (`GET /status` dan unduh QR PNG); tidak pernah melakukan blind retry pada `POST /v2/charge`, `cancel`, atau `expire`.
  - TLS verification selalu aktif (mendukung `MIDTRANS_CA_BUNDLE` opsional; tidak pernah memakai `withoutVerifying()` atau `verify => false`).
- `backend/app/Services/Payment/MidtransPaymentGateway.php`: Implementasi `PaymentGatewayInterface` yang di-bind di `AppServiceProvider`.
- `backend/app/Services/Payment/PaymentService.php`: Orkestrator transaksi QRIS (charge, status verification, webhook processing, exactly-once stock commit, QR proxy).
- `backend/app/Services/Payment/PaymentReconciliationService.php`: Rekonsiliasi periodik dan terkontrol untuk payment attempt `creating`, `unknown`, `pending`, dan `reconciliation_required`.

---

## 4. Audit & Migration Database (Non-Destruktif)

Status: **PASS**

- Backup database development dibuat dan diverifikasi sebelum migration:
  - `database/backup_db_twinslady_dev_pre_phase5.sql` (`74.520 bytes`, gitignored, `-- Dump completed on 2026-12-09 13:10:04`).
- Migration non-destruktif baru:
  - `backend/database/migrations/2026_12_09_000006_add_phase5_midtrans_payment_lifecycle_and_events.php`
  - Dijalankan pada `db_veloura_test` dan `db_twinslady_dev`: **21/21 migrations `[Ran]`**.
- Penambahan kolom pada `payments`:
  - `attempt_status`, `gateway_status`, `fraud_status`, `acquirer`, `qr_image_url`, `qr_string`, `last_status_checked_at`, `reconciliation_status`, `reconciliation_notes`, `status_check_attempts`, `inventory_committed_at`, serta `active_order_lock` (unique constraint yang menjamin maksimal satu active/unconfirmed payment attempt per order).
- Tabel audit baru `payment_events`:
  - Menyimpan event webhook, hasil charge, status check, cancel, expire, dan rekonsiliasi secara tahan lama (durable) dengan sanitasi payload dan status pemrosesan.
- Tidak ada `migrate:fresh`, `migrate:refresh`, `db:wipe`, atau penghapusan data historis pada `db_twinslady_dev`.

---

## 5. Endpoint REST API Pembayaran Phase 5

Status: **PASS** (Total 52 route aktif pada `api/v1`)

| Method | Endpoint | Middleware / Auth | Fungsi |
| :--- | :--- | :--- | :--- |
| `POST` | `/api/v1/orders/{id}/payment` | `auth:sanctum`, `throttle` | Membuat atau mengembalikan payment attempt QRIS Midtrans dinamis (idempoten) |
| `GET` | `/api/v1/orders/{id}/payment` | `auth:sanctum` | Membaca state payment attempt & order terkini dari database |
| `POST` | `/api/v1/orders/{id}/payment/refresh` | `auth:sanctum`, `throttle` | Memeriksa status otoritatif ke Midtrans `GET /v2/{order_id}/status` |
| `GET` | `/api/v1/orders/{id}/payment/qr` | `auth:sanctum` | Proxy terautentikasi gambar PNG QRIS dari host Midtrans allowlist (anti-SSRF) |
| `POST` | `/api/v1/payments/midtrans/notification` | CSRF-exempt khusus, `throttle` | Webhook Midtrans dengan verifikasi SHA-512 `MIDTRANS_SIGNATURE_SECRET_KEY` + server-side status check |

---

## 6. Implementasi Real QRIS Charge & Concurrency Control

Status: **PASS** (terverifikasi automated tests)

- Seluruh nominal (`gross_amount`) dihitung mutlak dari database (`orders.grand_total`), mengabaikan input nominal dari client.
- Validasi ketat: user login & aktif, pemilik order sah, order masih `menunggu_pembayaran`, reservasi stok masih `reserved` dan belum kedaluwarsa, `MIDTRANS_ENABLED=true`, `MIDTRANS_IS_PRODUCTION=false`.
- Tidak menahan DB lock saat panggilan HTTP eksternal ke Midtrans:
  1. Transaksi DB singkat A: lock order & kunci slot unik `active_order_lock = id_order` dengan status `creating`.
  2. Panggilan HTTP `POST /v2/charge` di luar transaksi DB.
  3. Transaksi DB singkat C: simpan `external_transaction_id`, `qr_image_url`, `qr_string`, `expired_at`, dan status `pending` (atau `unknown` bila timeout).
- Jika request duplikat masuk untuk order yang sudah memiliki attempt aktif, backend mengembalikan attempt yang sama tanpa membuat charge ganda di Midtrans.

---

## 7. Timeout Recovery & 404 Grace Handling

Status: **PASS** (terverifikasi automated tests)

- Jika `POST /v2/charge` mengalami timeout atau gangguan jaringan, payment attempt ditandai `attempt_status = unknown` dan `reconciliation_status = required`, dengan `active_order_lock` tetap dipertahankan agar tidak memicu charge ganda.
- Saat pemeriksaan status berikutnya (`refresh` atau `veloura:reconcile-payments`), bila Midtrans mengembalikan `404` dalam grace window, attempt tidak langsung dianggap gagal permanen sampai melewati batas grace atau dikonfirmasi tidak pernah tercipta di Midtrans.

---

## 8. Authenticated QR Image Proxy & Proteksi SSRF

Status: **PASS** (terverifikasi automated tests)

- Endpoint `GET /api/v1/orders/{id}/payment/qr` hanya dapat diakses oleh pemilik order (atau Admin/Super Admin) yang terautentikasi.
- Validasi ketat URL sebelum proxy fetch:
  - Skema wajib `https`.
  - Host wajib berada di `config('midtrans.allowed_qr_hosts')` (`api.sandbox.midtrans.com`, `api.midtrans.com`).
  - Memblokir host non-Midtrans, IP privat, dan skema non-HTTPS (teruji menolak `https://evil.example.com/...` dan host SSRF lainnya dengan HTTP 422/403).
- Response mengembalikan `image/png` dengan `Cache-Control: private, no-store` sehingga Flutter Web dapat merender QRIS via `Image.memory` tanpa kendala CORS dan tanpa mengekspos Server Key ke browser.

---

## 9. Verifikasi Status Pembayaran & Validasi Integritas Transaksi

Status: **PASS** (terverifikasi automated tests)

- `PaymentService::verifyAndApplyGatewayStatus()` memvalidasi seluruh field otoritatif dari respons `GET /v2/{order_id}/status`:
  - `order_id` cocok dengan `payments.external_order_id`.
  - `gross_amount` cocok persis dengan `payments.amount_to_pay` (perbandingan nilai numerik integer/decimal presisi).
  - `currency` adalah `IDR`.
  - `payment_type` adalah `qris`.
  - `fraud_status` (bila ada) harus `accept`; nilai `deny` atau `challenge` tidak pernah melunaskan pesanan.
- Status `pending` tidak pernah menandai pesanan sebagai lunas (`paid`).
- Ketidakcocokan data menandai `reconciliation_status = required` dan mencatat event audit tanpa menaikkan status order ke `diproses`.

---

## 10. Exactly-Once Atomic Stock Commit pada Verified Settlement

Status: **PASS** (terverifikasi automated tests)

- Saat pembayaran terverifikasi `settlement`:
  - Transaksi DB mengunci `payments`, `orders`, dan `product_variants` (`lockForUpdate()`).
  - Mengecek marker idempoten `payments.inventory_committed_at`.
  - Jika belum pernah di-commit dan `orders.reservation_status === 'reserved'`:
    - Mengurangi `product_variants.stock -= qty` dan `product_variants.reserved_stock -= qty` secara atomik (sehingga `available_stock` tetap stabil dan tidak terjadi pengurangan ganda).
    - Mengisi `payments.inventory_committed_at`, `payments.payment_status = 'paid'`, `orders.payment_status = 'paid'`, `orders.order_status = 'diproses'`, `orders.reservation_status = 'committed'`.
    - Mencatat audit trail `StockAdjustment` untuk setiap varian.
  - Pengulangan webhook atau refresh setelah `settlement` bersifat idempoten penuh (stok tidak pernah berkurang dua kali).

---

## 11. Webhook Midtrans & Kontrak Signature Secret Key (Pasca 28 Okt 2026)

Status: **PASS (Automated Verification)** / **DEFERRED (Live Midtrans Delivery ke localhost)**

- `MidtransWebhookController::notify` (`POST /api/v1/payments/midtrans/notification`) dikecualikan secara sempit di `VerifyCsrfToken.php`.
- Verifikasi tanda tangan menggunakan **SHA-512 dengan `MIDTRANS_SIGNATURE_SECRET_KEY`** (BUKAN `MIDTRANS_SERVER_KEY`):
  `hash('sha512', $orderId . $statusCode . $grossAmountRaw . $signatureSecretKey)` dibandingkan dengan `hash_equals()`.
- `gross_amount` mentah dari payload dipertahankan persis (mis. `"150000.00"`) untuk perhitungan hash.
- Setelah signature valid, backend tetap melakukan verifikasi otoritatif server-side ke `GET /v2/{order_id}/status` sebelum mengubah state order/stok.
- Duplikasi webhook dan out-of-order notification (mis. `pending` datang setelah `settlement`) ditangani aman tanpa rollback status lunas.
- Pengiriman webhook live dari server Midtrans ke `localhost` berstatus **DEFERRED** sampai tersedia endpoint HTTPS publik yang aman (mis. staging/production). Untuk pengembangan lokal, pembaruan status real-time berjalan melalui `POST /api/v1/orders/{id}/payment/refresh` dan polling terkontrol.

---

## 12. Penanganan Late Settlement & Rekonsiliasi Tanpa Stok Negatif

Status: **PASS** (terverifikasi automated tests)

- Jika `settlement` terverifikasi datang setelah reservasi order sudah `released` atau `expired` (mis. batas waktu habis tepat sebelum pembayaran terselesaikan):
  - Sistem TIDAK memaksa pengurangan stok hingga negatif.
  - Payment ditandai `attempt_status = reconciliation_required`, `reconciliation_status = required`, `reconciliation_notes` diisi keterangan jelas, dan dicatat di `payment_events` (`late_settlement_reconcile`) untuk peninjauan manual Admin/Super Admin.
  - Tidak ada auto-refund (sesuai izin key Midtrans `Refund Transaction: None`).

---

## 13. Pembatalan & Kedaluwarsa Aman (Midtrans-Aware)

Status: **PASS** (terverifikasi automated tests)

- `OrderReservationService::cancelOrder()` dan `expireDueOrders()` kini terintegrasi dengan Midtrans:
  - Jika order belum memiliki payment attempt di Midtrans, reservasi stok langsung dilepaskan seperti Phase 4.
  - Jika order memiliki payment attempt di Midtrans, backend memverifikasi status dan/atau memanggil `POST /v2/{order_id}/cancel` atau `POST /v2/{order_id}/expire` terlebih dahulu.
  - Jika Midtrans tidak dapat dijangkau (network error) atau status pembayaran masih ambigu, `reserved_stock` **TIDAK** dilepaskan secara sembarangan; attempt ditandai `reconciliation_status = required` agar diselesaikan oleh `veloura:reconcile-payments`.
  - Jika ternyata transaksi di Midtrans sudah `settlement`, pembatalan ditolak dengan aman dan status pesanan disinkronkan ke lunas.

---

## 14. Command Rekonsiliasi & Diagnostik Artisan

Status: **PASS (Config Check)** / **BLOCKED (Live Outbound di Agent Shell)**

- `php artisan veloura:reconcile-payments`:
  - Terdaftar di `backend/routes/console.php` setiap 5 menit (`withoutOverlapping`).
  - Memproses attempt berstatus `creating`, `unknown`, `pending` yang melewati batas waktu, atau `reconciliation_required` secara terukur dan idempoten.
- `php artisan veloura:check-midtrans`:
  - Memeriksa keberadaan seluruh environment variable dan konfigurasi Sandbox tanpa mencetak secret. Hasil: **PASS**.
- `php artisan veloura:check-midtrans --live`:
  - Menguji konektivitas TLS + HTTP Basic Auth read-only ke `GET /v2/VELOURA-DIAG-CHECK-000/status` (tanpa membuat transaksi).
  - Di terminal Agent, hasil: **BLOCKED** (`gateway_unreachable`) karena pembatasan jaringan/proxy terminal Agent. Pengguna wajib menjalankan perintah ini di Windows PowerShell lokal sebelum uji Sandbox (lihat Bagian 20).

---

## 15. Isolasi Pendapatan Sandbox vs Production (Admin & Super Admin)

Status: **PASS**

- `AdminOrderController::index` memisahkan metrik secara tegas:
  - `verified_revenue` & `paid_orders_count`: hanya menghitung transaksi Production terverifikasi (`gateway_environment = 'production'`). Selama Phase 5 (Sandbox-only), nilai ini tetap `Rp 0`.
  - `sandbox_settled_count` & `sandbox_settled_revenue`: metrik terpisah khusus transaksi Sandbox Simulator.
- `AdminDashboardPage` dan `SADashboardPage` menampilkan pendapatan Production secara terpisah dan menampilkan indikator oranye eksplisit untuk transaksi Sandbox (`Sandbox Simulator: X transaksi (Rp ...) - Bukan uang nyata`).
- `AdminOrdersPage` menampilkan badge `SANDBOX` pada kartu pesanan Sandbox.
- Tidak ada tombol persetujuan pembayaran manual ("Approve Payment") untuk transaksi QRIS dalam mode operasional API.

---

## 16. Integrasi Flutter Web & UI Pembayaran QRIS

Status: **PASS** (`flutter analyze --no-pub`: No issues found)

- `lib/core/network/api_client.dart`: Menambahkan `getBytes(String path)` dengan cookie sesi Sanctum dan error handling `ApiException`.
- `lib/data/models/gateway_payment_model.dart`: Model lengkap untuk respons `PaymentResource`.
- `lib/data/models/order_model.dart`: Mendukung `isSandbox` dan `gatewayPayment`.
- `lib/data/repositories/api_payment_repository.dart`: Implementasi nyata `PaymentRepository` tanpa fallback ke `MockPaymentRepository` (`initiateQrisPayment`, `fetchPaymentStatus`, `refreshPaymentStatus`, `fetchQrImageBytes`).
- `lib/features/customer/providers/payment_provider.dart`: Menghubungkan `paymentRepositoryProvider` ke `ApiPaymentRepository`.
- `lib/features/customer/payment_instruction_screen.dart`:
  - Mempertahankan penuh tema pink-putih VELOURA, font Poppins, dan struktur kartu existing.
  - Menampilkan banner jujur saat `MIDTRANS_ENABLED=false` tanpa QR palsu.
  - Saat `MIDTRANS_ENABLED=true`, membuat/memuat QRIS dinamis, merender PNG asli melalui `Image.memory`, menampilkan nomor invoice `VLR-...`, `ID Gateway`, batas waktu QRIS, banner `MODE SANDBOX`, status rekonsiliasi/error, serta tombol **Buat QRIS Pembayaran**, **Cek Status Pembayaran**, **Batalkan Pesanan**, **Buka Detail Pesanan Lengkap**, dan **Kembali ke Pesanan Saya**.
  - Polling terkontrol setiap 12 detik dengan deduplikasi request in-flight, berhenti otomatis setelah 5 error beruntun, saat mencapai status terminal (`settled`/`expired`/`cancelled`/`denied`), saat halaman ditutup (`dispose`), atau saat pengguna logout.

---

## 17. Preservasi Branding, UI/UX, dan Fitur Existing

Status: **PASS**

- Logo VELOURA, Splash Screen, tema pink-putih (`#E91E63`, `#FF80AB`, `#FFF0F5`, `#C93C5A`), font Poppins, Floating Bottom Navigation Bar, GoRouter, Riverpod, Firebase Google Auth, Sanctum/CSRF, RBAC 3 role, Click & Collect, katalog, wishlist, keranjang, checkout, dan MariaDB tetap dipertahankan 100%.
- QRIS tetap satu-satunya metode pembayaran aktif (`admin_fee = 0`); DANA dan Virtual Account tetap tidak aktif.

---

## 18. Keamanan Aplikasi & Audit Dependency

Status: **PASS**

- `composer validate --strict`: **PASS** (`./composer.json is valid`).
- `composer check-platform-reqs`: **PASS** (PHP 8.4.28 dan seluruh ekstensi `success`).
- `composer audit`: **PASS** (`No security vulnerability advisories found.`).
- Tidak ada `verify => false`, tidak ada `Http::withoutVerifying()`, tidak ada logging secret, tidak ada kredensial di Flutter/Git.

---

## 19. Ringkasan Hasil Pengujian Otomatis

| Pemeriksaan | Status | Hasil Aktual |
| :--- | :--- | :--- |
| `composer validate --strict` | **PASS** | `./composer.json is valid` |
| `composer check-platform-reqs` | **PASS** | PHP 8.4.28 & semua ekstensi `success` |
| `composer audit` | **PASS** | `No security vulnerability advisories found.` |
| `php artisan migrate:status` | **PASS** | 21/21 migrations `[Ran]` (`db_twinslady_dev` & `db_veloura_test`) |
| `php artisan route:list --path=api/v1` | **PASS** | 52 routes aktif (5 route payment/webhook baru) |
| `php artisan veloura:check-midtrans` | **PASS** | Semua key present, mode Sandbox enforced |
| `php artisan veloura:check-midtrans --live` (Agent shell) | **BLOCKED** | `gateway_unreachable` di terminal Agent (uji ulang di PowerShell lokal) |
| `php artisan test` | **PASS** | **63 passed (549 assertions)**, 0 failed (`7.64s`) di `db_veloura_test` |
| `flutter analyze --no-pub` | **PASS** | `No issues found! (ran in 13.2s)` |
| `flutter test --no-pub --reporter expanded` (Agent shell) | **BLOCKED** | Lihat Bagian 28 (kendala proxy loopback HTTP 403 di terminal Agent) |
| Live Midtrans Sandbox QRIS Payment (End-to-End) | **DEFERRED (Menunggu Uji Manual Pengguna)** | Memerlukan aktivasi `MIDTRANS_ENABLED=true` & Midtrans Sandbox Simulator oleh pengguna |
| Live Midtrans Webhook Delivery ke `localhost` | **DEFERRED** | Memerlukan endpoint HTTPS publik (verifikasi signature & alur sudah lulus di PHPUnit) |

---

## 20. Panduan Pengujian Manual Midtrans Sandbox Simulator (Untuk Pengguna)

Ikuti langkah berikut pada **Windows PowerShell lokal** Anda (di luar terminal Agent):

1. Pastikan MariaDB XAMPP berjalan pada `127.0.0.1:3306`.
2. Siapkan PATH PHP 8.4:
   ```powershell
   $env:Path = "C:\tools\php84;C:\ProgramData\ComposerSetup\bin;$env:Path"
   ```
3. Uji konektivitas langsung ke Midtrans Sandbox (read-only, tanpa membuat transaksi):
   ```powershell
   Set-Location C:\xampp\htdocs\VELOURA\backend
   php artisan veloura:check-midtrans --live
   ```
   Pastikan muncul status HTTP `404` / `200` yang menandakan TLS dan Server Key diterima oleh `api.sandbox.midtrans.com` (bukan `401` dan bukan `gateway_unreachable`).
4. Setelah step 3 lulus, ubah pada `C:\xampp\htdocs\VELOURA\backend\.env`:
   ```dotenv
   MIDTRANS_ENABLED=true
   MIDTRANS_IS_PRODUCTION=false
   ```
   **JANGAN** mengubah `MIDTRANS_IS_PRODUCTION` menjadi `true`.
5. Bersihkan cache config Laravel:
   ```powershell
   php artisan config:clear
   ```
6. Jalankan backend Laravel pada port `8000`:
   ```powershell
   php artisan serve --host=localhost --port=8000
   ```
7. Di jendela PowerShell kedua, jalankan Flutter Web pada port `8080`:
   ```powershell
   Set-Location C:\xampp\htdocs\VELOURA
   flutter run -d chrome --web-port=8080
   ```
8. Login sebagai **Customer** (email/password atau Google Authentication).
9. Pilih produk aktif yang memiliki stok tersedia, tambahkan ke Keranjang, dan lakukan **Checkout**.
10. Verifikasi halaman **Pembayaran QRIS** menampilkan:
    - Banner `MODE SANDBOX`
    - Nomor Invoice `VLR-...`
    - Gambar QRIS asli dari Midtrans Sandbox
    - `ID Gateway` (salin jika diperlukan)
11. Buka **Midtrans Sandbox Simulator**: https://simulator.sandbox.midtrans.com/ -> pilih menu **QRIS**.
12. Gunakan QRIS URL/gambar atau scan/simulasikan pembayaran pada simulator Midtrans Sandbox sampai status menjadi **Settlement**.
13. Kembali ke tab VELOURA: tunggu polling otomatis (12 detik) atau tekan **"Cek Status Pembayaran"**.
14. Verifikasi:
    - Status pembayaran berubah menjadi **Lunas (Terverifikasi)**.
    - Status pesanan berubah menjadi **Diproses**.
    - `stock` fisik dan `reserved_stock` berkurang tepat satu kali di database (`available_stock` konsisten).
    - Refresh browser: status tetap **Diproses / Lunas**.
15. Login sebagai **Admin Toko** / **Super Admin**:
    - Verifikasi pesanan bertanda badge `SANDBOX`.
    - Verifikasi `Total Uang Masuk Toko (Production)` tetap `Rp 0`, sedangkan transaksi uji muncul terpisah di indikator `Sandbox Simulator`.
16. Uji juga skenario **Batalkan Pesanan** pada pesanan baru yang belum dibayar -> pastikan status menjadi `Dibatalkan` dan `reserved_stock` kembali dilepaskan.
17. Jalankan juga pengujian widget/unit Flutter secara lokal di PowerShell:
    ```powershell
    Set-Location C:\xampp\htdocs\VELOURA
    flutter test --reporter expanded
    ```
18. Setelah selesai menguji, Anda dapat mengembalikan `MIDTRANS_ENABLED=false` bila tidak sedang menguji Sandbox.

---

## 21. Daftar File Baru (Created)

- `backend/config/midtrans.php`
- `backend/database/migrations/2026_12_09_000006_add_phase5_midtrans_payment_lifecycle_and_events.php`
- `backend/app/Models/PaymentEvent.php`
- `backend/app/Services/Payment/MidtransException.php`
- `backend/app/Services/Payment/MidtransClient.php`
- `backend/app/Services/Payment/MidtransPaymentGateway.php`
- `backend/app/Services/Payment/PaymentService.php`
- `backend/app/Services/Payment/PaymentReconciliationService.php`
- `backend/app/Http/Resources/Api/V1/PaymentResource.php`
- `backend/app/Http/Controllers/Api/V1/PaymentController.php`
- `backend/app/Http/Controllers/Api/V1/MidtransWebhookController.php`
- `backend/app/Console/Commands/ReconcilePaymentsCommand.php`
- `backend/app/Console/Commands/CheckMidtransCommand.php`
- `backend/tests/Feature/MidtransPaymentGatewayPhase5Test.php`
- `lib/data/models/gateway_payment_model.dart`
- `lib/data/repositories/api_payment_repository.dart`
- `docs/finalization/07_midtrans_payment_gateway_report.md`

---

## 22. Daftar File Diubah (Modified)

- `backend/.env.example`
- `backend/config/veloura.php`
- `backend/app/Providers/AppServiceProvider.php`
- `backend/app/Http/Middleware/VerifyCsrfToken.php`
- `backend/app/Models/Payment.php`
- `backend/app/Services/Transaction/OrderReservationService.php`
- `backend/app/Http/Resources/Api/V1/OrderResource.php`
- `backend/app/Http/Controllers/Api/V1/OrderController.php`
- `backend/app/Http/Controllers/Api/V1/AdminOrderController.php`
- `backend/routes/api.php`
- `backend/routes/console.php`
- `lib/core/network/api_client.dart`
- `lib/data/models/checkout_preview_model.dart`
- `lib/data/models/order_model.dart`
- `lib/features/customer/providers/payment_provider.dart`
- `lib/features/customer/payment_instruction_screen.dart`
- `lib/features/admin/providers/admin_order_provider.dart`
- `lib/features/admin/admin_dashboard_page.dart`
- `lib/features/admin/admin_orders_page.dart`
- `lib/features/super_admin/providers/sa_order_provider.dart`
- `lib/features/super_admin/sa_dashboard_page.dart`

---

## 23. Bug yang Ditemukan & Diperbaiki Selama Phase 5

1. **`PaymentController::store` mengembalikan HTTP `200` alih-alih `201` pada charge baru**: `$payment->fresh()` mereset properti `$wasRecentlyCreated` menjadi `false`. Diperbaiki di `PaymentService::finalizeChargeResponse()` dengan menetapkan `$fresh->wasRecentlyCreated = true`.
2. **Truncated column `payment_events.processing_status` (`varchar(30)`)**: Nilai `'late_settlement_reconciliation_required'` (39 karakter) memicu `SQLSTATE[22001]`. Diperbaiki menjadi `'late_settlement_reconcile'` disertai guard `mb_substr($processingStatus, 0, 30)` pada `PaymentService::recordEvent()`.
3. **Konflik `Http::fake()` berulang pada test Laravel 13**: Beberapa pemanggilan `Http::fake()` dalam satu test case menumpuk stub sebelumnya. Diperbaiki dengan satu closure `Http::fake()` berbasis state lokal per test case.
4. **Import `dart:typed_data` tidak perlu di `payment_instruction_screen.dart`**: Dihapus sehingga `flutter analyze --no-pub` lulus `No issues found!`.

---

## 24. Status Integrasi Webhook & Perbedaan Kontrak Midtrans

- Verifikasi webhook mematuhi perubahan Midtrans efektif **28 Oktober 2026**, yakni menggunakan **`MIDTRANS_SIGNATURE_SECRET_KEY`** terpisah (bukan `MIDTRANS_SERVER_KEY`) untuk SHA-512 signature.
- Seluruh payload webhook dianggap tidak tepercaya sampai signature tervalidasi dan dikonfirmasi ulang melalui `GET /v2/{order_id}/status`.

---

## 25. Status Isolasi Database Testing vs Development

Status: **PASS**

- Seluruh 63 PHPUnit tests berjalan pada `db_veloura_test` (`DatabaseSchemaCompatibilityTest` memverifikasi isolasi).
- Database `db_twinslady_dev` hanya menerima migration non-destruktif `2026_12_09_000006` setelah backup terverifikasi dibuat.

---

## 26. Status Keamanan File `.env` & Rahasia

Status: **PASS**

- `backend/.env` tetap di-ignore Git.
- `MIDTRANS_SERVER_KEY` dan `MIDTRANS_SIGNATURE_SECRET_KEY` tidak pernah muncul di source code, log, terminal, maupun laporan ini.

---

## 27. Status Kesiapan Production

Status: **NOT READY / INTENTIONALLY BLOCKED (Sandbox Only)**

- Phase 5 secara sengaja mengunci lingkungan ke **Midtrans Sandbox ONLY** (`MIDTRANS_IS_PRODUCTION=false`, `force_sandbox_only = true`).
- Perpindahan ke Production baru boleh dilakukan setelah seluruh fase operasional (termasuk Click & Collect fulfillment, audit keamanan Production, HTTPS webhook publik, dan aktivasi merchant Midtrans resmi) selesai dan disetujui pengguna.

---

## 28. Hasil `flutter test` di Lingkungan Agent

Status: **BLOCKED (Proxy Loopback Terminal Agent)**

- Menjalankan `flutter test --no-pub --reporter expanded` di terminal Agent terhambat oleh konfigurasi proxy loopback lingkungan Agent (`HTTP 403`), sama seperti yang tercatat pada Phase 1B sampai Phase 4.
- Analisis statis (`flutter analyze --no-pub`) lulus bersih (**0 issues**).
- Tindakan manual pengguna: jalankan `flutter test --reporter expanded` melalui Windows PowerShell lokal.

---

## 29. Kendala yang Masih Tersisa

1. Pengujian outbound live `php artisan veloura:check-midtrans --live` terblokir di terminal Agent (`gateway_unreachable`), sehingga perlu dijalankan dari Windows PowerShell lokal pengguna.
2. Pengujian `flutter test` terblokir proxy loopback di terminal Agent (`HTTP 403`), sehingga perlu dijalankan dari Windows PowerShell lokal pengguna.
3. Pengiriman webhook live dari server Midtrans ke `localhost` belum dapat dilakukan tanpa HTTPS public URL (`DEFERRED`); pembaruan status lokal dilayani oleh endpoint `refresh` dan polling terkontrol.

---

## 30. Tindakan Manual yang Diperlukan Pengguna

1. Jalankan `php artisan veloura:check-midtrans --live` di Windows PowerShell lokal untuk memverifikasi TLS & kredensial Midtrans Sandbox secara nyata.
2. Jalankan `flutter test --reporter expanded` di Windows PowerShell lokal untuk verifikasi widget/unit test Flutter.
3. Ubah `MIDTRANS_ENABLED=true` pada `backend/.env` saat siap melakukan uji end-to-end dengan Midtrans Sandbox Simulator (ikuti Bagian 20).

---

## 31. Rekomendasi Checkpoint Git

Perubahan Phase 5 belum di-commit atau di-push otomatis. Setelah pengguna memverifikasi uji lokal, perubahan dapat di-commit pada branch `phase-5-midtrans-payment-gateway` (pastikan `backend/.env` dan `database/backup_*.sql` tetap tidak ter-stage).

---

## 32. Status Kesiapan Phase 6 (Click & Collect Fulfillment, Pickup Code & Operasional Admin)

Status: **READY AFTER MANUAL SANDBOX VERIFICATION**

Fondasi pembayaran nyata Midtrans Core API QRIS Sandbox telah terpasang lengkap dari backend Laravel 13, MariaDB, hingga Flutter Web. Phase 5 berhenti di sini sesuai batasan pengerjaan. Phase 6 tidak dijalankan otomatis sampai pengguna menyelesaikan verifikasi manual Midtrans Sandbox Simulator dan memberikan instruksi berikutnya.
