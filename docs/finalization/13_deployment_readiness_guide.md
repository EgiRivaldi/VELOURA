# VELOURA - PANDUAN DEPLOYMENT READINESS, LAN TESTING & WEBHOOK STAGING

---

## 1. Klasifikasi Kesiapan Deployment (Terpisah)

| Kategori | Status | Ringkasan |
| :--- | :--- | :--- |
| **A. Local Demonstration Ready** | **PASS** | Backend Laravel 13, MariaDB, Flutter Web (debug & release build), 3 role, Google Auth, Midtrans Sandbox QRIS, Click & Collect, Notifikasi, dan Laporan CSV/PDF siap didemonstrasikan lokal. |
| **B. LAN Demonstration Ready** | **PARTIAL (Memerlukan Setup Manual)** | `ApiConfig` mendukung `--dart-define=VELOURA_API_BASE_URL`, namun akses HP di Wi-Fi memerlukan konfigurasi HTTPS reverse proxy / CORS / Sanctum stateful domain yang sesuai (lihat Bagian 2). |
| **C. Production Ready** | **BLOCKED / NOT READY** | Belum siap Production. Lihat daftar blocker wajib pada `15_security_and_production_checklist.md`. |

---

## 2. Panduan Pengujian LAN Aman Melalui Smartphone (Tanpa Android Studio)

`localhost` pada browser HP merujuk ke HP itu sendiri, bukan laptop Anda.

### Opsi A (Disarankan): Reverse Proxy HTTPS Lokal (Same-Origin)
1. Cari alamat IP LAN laptop melalui `ipconfig` (contoh: `192.168.1.25`).
2. Gunakan reverse proxy lokal dengan sertifikat HTTPS yang dipercaya perangkat (mis. Caddy/Nginx + `mkcert`) yang merutekan `/api/*` dan `/sanctum/*` ke `http://127.0.0.1:8000` dan `/` ke `build/web`.
3. Bangun Flutter Web dengan `--dart-define=VELOURA_API_BASE_URL=https://<hostname-lan>/api/v1`.
4. Tambahkan `<hostname-lan>` ke `SANCTUM_STATEFUL_DOMAINS`, `CORS_ALLOWED_ORIGINS`, dan Firebase Console -> **Authorized Domains** jika ingin menguji Google Login.

### Opsi B (Terbatas - Hanya Data Uji Non-Sensitif di Wi-Fi Terpercaya)
Jika HTTPS lokal belum tersedia:
- Jalankan pengujian HTTP LAN **hanya menggunakan akun uji sementara** (JANGAN gunakan akun pribadi, akun utama Admin/Super Admin, atau Google ID Token melalui HTTP polos).
- Google Login pada alamat IP LAN HTTP tidak didukung dan tidak boleh diklaim berfungsi.
- **DILARANG**: membuka port MariaDB `3306` atau `phpMyAdmin` ke jaringan LAN/umum, atau menonaktifkan Windows Firewall.

---

## 3. Mitigasi Risiko Workspace di Dalam `C:\xampp\htdocs\VELOURA`

Karena repository berada di dalam `C:\xampp\htdocs\`, apabila Apache XAMPP dijalankan, seluruh folder di bawah `htdocs` berisiko dapat diakses melalui `http://localhost/VELOURA/...`:
- **Risiko**: eksposur `backend/.env`, `backend/storage`, `database/backup_*.sql`, `.git/`, `composer.json`.
- **Mitigasi Aman (Tindakan Manual Pengguna)**:
  1. Matikan service **Apache** pada XAMPP Control Panel selama menggunakan `php artisan serve` + `flutter run` (cukup jalankan service **MySQL/MariaDB** saja).
  2. Untuk deployment produksi atau Apache VirtualHost, arahkan `DocumentRoot` **hanya** ke `backend/public` (API) dan `build/web` (SPA), serta blokir akses `.git`, `.env`, dan folder `database/`.

---

## 4. Konfigurasi Live Webhook Midtrans untuk Future Staging

Status saat ini: **DEFERRED** (localhost tidak menerima webhook publik; pembaruan status lokal menggunakan polling & `veloura:reconcile-payments`).

Saat domain staging HTTPS tersedia:
1. Pastikan endpoint `POST https://<staging-domain>/api/v1/payments/midtrans/notification` dapat diakses HTTPS dengan sertifikat TLS valid.
2. Pastikan `MIDTRANS_SIGNATURE_SECRET_KEY` (kontrak pasca-28 Oktober 2026) terisi pada `.env` staging.
3. Masukkan URL tersebut pada Midtrans Sandbox Dashboard -> **Settings -> Configuration -> Payment Notification URL**.
4. Lakukan transaksi uji dan verifikasi pencatatan baris `source = 'webhook'` dengan `signature_valid = 1` pada tabel `payment_events`.
