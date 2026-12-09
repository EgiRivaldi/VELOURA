# VELOURA - E-Commerce Fashion Click & Collect

Aplikasi E-Commerce Fashion berbasis **Flutter Web** & **Laravel 13 REST API** dengan konsep **Click & Collect** (pesan online, bayar via Midtrans Dynamic QRIS, ambil barang langsung di toko menggunakan Pickup Code kriptografis).

---

## Fitur Utama

- **Customer**:
  - Registrasi & Login email/password, serta Login/Daftar dengan **Google (Firebase Authentication `veloura-13191`)** + Account Linking aman.
  - Katalog produk, filter kategori (Tas, Sepatu, Sandal, Dompet), pencarian, varian warna/ukuran, Wishlist, dan Keranjang Belanja persisten di MariaDB.
  - Checkout atomik dengan perhitungan harga di server, idempotency key, reservasi stok (`reserved_stock`), dan nomor invoice `VLR-...`.
  - Pembayaran **Dynamic QRIS Midtrans Core API (Sandbox)**, proxy gambar QRIS anti-SSRF, polling status terkontrol, pembatalan aman, dan kedaluwarsa otomatis.
  - **Tiket Pengambilan (Pickup Code `VLR-XXXXXX`)** dan **Notifikasi In-App** persisten.
- **Admin Toko**:
  - Dashboard operasional nyata (produk aktif/nonaktif/habis, varian stok rendah, antrean pesanan, riwayat penyesuaian stok).
  - CRUD Kategori, Produk, Varian, Upload Foto Produk aman, dan Penyesuaian Stok transaksional (`stock_adjustments`).
  - Pengelolaan Click & Collect: **Tandai Siap Diambil**, **Validasi Kode Pengambilan** (rate-limited), dan **Konfirmasi Penyerahan Barang** atomik anti-reuse.
- **Super Admin**:
  - Dashboard bisnis nyata dengan pemisahan ketat **Sandbox** vs **Production**.
  - Manajemen akun Admin Toko (buat, edit, cari, nonaktifkan + pencabutan sesi instan, reset password sementara, kewajiban ganti password pertama kali).
  - Laporan Penjualan (periode WIB `Asia/Jakarta`), grafik tren, produk terlaris, snapshot inventori, serta **Ekspor CSV (Excel-safe)** dan **PDF** ber-branding VELOURA.
  - Pengaturan Toko Click & Collect persisten & Log Audit Administratif.

---

## Arsitektur & Teknologi

```mermaid
flowchart LR
  FW["Flutter Web (Riverpod + GoRouter)"] -->|"HTTPS/HTTP + Sanctum Cookie + CSRF"| API["Laravel 13.46 REST API (PHP 8.4)"]
  FW -->|"Google Popup"| FB["Firebase Auth (veloura-13191)"]
  API -->|"RS256 Public Key Verify"| FB
  API -->|"Eloquent + Row Locks"| DB[("MariaDB Lokal")]
  API -->|"Core API QRIS (Sandbox)"| MT["Midtrans Sandbox API"]
  MT -.->|"Webhook / Status Check"| API
```

- **Frontend**: Flutter 3.47.4 / Dart 3.13.3, Riverpod, GoRouter, tema pink-putih & Poppins.
- **Backend**: Laravel 13.46.0, PHP 8.4.28, Laravel Sanctum 4.5.0, Composer 2.11.3.
- **Database**: MariaDB (XAMPP lokal untuk development).

---

## Prasyarat Instalasi Lokal

1. **PHP 8.4 NTS** (mis. `C:\tools\php84\php.exe` dengan `curl.cainfo` & `openssl.cafile` menunjuk ke `cacert.pem`).
2. **Composer 2.11+**.
3. **XAMPP MariaDB** (terikat ke `127.0.0.1:3306`).
4. **Flutter SDK 3.47+**.

---

## Setup & Menjalankan Aplikasi

### 1. Siapkan Environment Backend
```powershell
$env:Path = "C:\tools\php84;C:\ProgramData\ComposerSetup\bin;$env:Path"
cd C:\xampp\htdocs\VELOURA\backend
composer install
copy .env.example .env
php artisan key:generate
```
Isi konfigurasi database lokal (`DB_DATABASE`, `DB_USERNAME`, `DB_PASSWORD`), Firebase Project ID (`veloura-13191`), serta kredensial **Midtrans Sandbox** (`MIDTRANS_ENABLED=false`, `MIDTRANS_IS_PRODUCTION=false`, `MIDTRANS_MERCHANT_ID`, `MIDTRANS_SERVER_KEY`, `MIDTRANS_SIGNATURE_SECRET_KEY`) pada `backend\.env`.

> **PENTING**: Jangan pernah menyimpan file `.env`, backup SQL, atau private key ke Git. Jangan aktifkan `MIDTRANS_IS_PRODUCTION=true` pada lingkungan development.

### 2. Jalankan Migration & Seeder Kategori
```powershell
php artisan migrate
php artisan db:seed --class=CategorySeeder
```

### 3. Provisioning Akun Super Admin & Admin Toko
Gunakan perintah Artisan interaktif resmi (tidak ada password hardcoded di source code):
```powershell
php artisan veloura:create-super-admin
php artisan veloura:create-admin
```

### 4. Jalankan Backend, Scheduler & Frontend
- **Terminal 1 (Backend Laravel)**:
  ```powershell
  $env:Path = "C:\tools\php84;C:\ProgramData\ComposerSetup\bin;$env:Path"
  cd C:\xampp\htdocs\VELOURA\backend
  php artisan serve --host=localhost --port=8000
  ```
- **Terminal 2 (Scheduler untuk Expiration & Midtrans Reconciliation)**:
  ```powershell
  $env:Path = "C:\tools\php84;C:\ProgramData\ComposerSetup\bin;$env:Path"
  cd C:\xampp\htdocs\VELOURA\backend
  php artisan schedule:work
  ```
- **Terminal 3 (Flutter Web)**:
  ```powershell
  cd C:\xampp\htdocs\VELOURA
  flutter pub get
  flutter run -d chrome --web-port=8080 --dart-define=VELOURA_API_BASE_URL=http://localhost:8000/api/v1
  ```

---

## Automated Tests & Release Build

```powershell
# Backend (terisolasi pada db_veloura_test)
$env:Path = "C:\tools\php84;C:\ProgramData\ComposerSetup\bin;$env:Path"
cd C:\xampp\htdocs\VELOURA\backend
composer validate --strict
composer audit
php artisan test

# Frontend
cd C:\xampp\htdocs\VELOURA
flutter analyze
flutter test --reporter expanded
flutter build web --release --dart-define=VELOURA_API_BASE_URL=http://localhost:8000/api/v1
```

---

## Dokumentasi Finalisasi

- [10_final_audit_report.md](docs/finalization/10_final_audit_report.md): Laporan Audit Final Phase 8
- [11_final_testing_matrix.md](docs/finalization/11_final_testing_matrix.md): Matriks Pengujian Lengkap
- [12_installation_and_operation_guide.md](docs/finalization/12_installation_and_operation_guide.md): Panduan Instalasi & Operasional
- [13_deployment_readiness_guide.md](docs/finalization/13_deployment_readiness_guide.md): Panduan Deployment, LAN Testing & Webhook Staging
- [14_database_backup_and_recovery.md](docs/finalization/14_database_backup_and_recovery.md): Backup, Restore & Rencana Upgrade MariaDB
- [15_security_and_production_checklist.md](docs/finalization/15_security_and_production_checklist.md): Checklist Keamanan & Pra-Production
- [16_demo_scenario.md](docs/finalization/16_demo_scenario.md): Skenario Demonstrasi End-to-End 28 Langkah

---

## Status Deployment Saat Ini

- **Local Demonstration Ready**: **PASS** (dengan Midtrans Sandbox Simulator).
- **LAN Demonstration Ready**: **PARTIAL / MANUAL SETUP REQUIRED** (lihat [13_deployment_readiness_guide.md](docs/finalization/13_deployment_readiness_guide.md)).
- **Production Ready**: **BLOCKED / NOT READY** (memerlukan server Production HTTPS, upgrade MariaDB 10.4 EOL ke LTS, konfigurasi SMTP, Firebase revocation check, live webhook staging/production, dan aktivasi merchant Midtrans Production resmi).
