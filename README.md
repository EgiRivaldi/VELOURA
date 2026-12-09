<p align="center">
  <img src="assets/branding/veloura_logo.png" alt="Logo Resmi VELOURA" width="180" />
</p>

<h1 align="center">VELOURA</h1>
<p align="center">
  <strong>Aplikasi E-Commerce Fashion Berbasis Mobile dengan Sistem Click &amp; Collect</strong>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Flutter-3.47.4-02569B?logo=flutter&logoColor=white" alt="Flutter 3.47.4" />
  <img src="https://img.shields.io/badge/Dart-3.13.3-0175C2?logo=dart&logoColor=white" alt="Dart 3.13.3" />
  <img src="https://img.shields.io/badge/Laravel-13.46.0-FF2D20?logo=laravel&logoColor=white" alt="Laravel 13.46.0" />
  <img src="https://img.shields.io/badge/PHP-8.4.28-777BB4?logo=php&logoColor=white" alt="PHP 8.4.28" />
  <img src="https://img.shields.io/badge/MariaDB-10.4-003545?logo=mariadb&logoColor=white" alt="MariaDB" />
  <img src="https://img.shields.io/badge/Firebase_Auth-Google_Sign--In-FFCA28?logo=firebase&logoColor=black" alt="Firebase Auth" />
  <img src="https://img.shields.io/badge/Midtrans_Core_API-QRIS_Sandbox-002D72" alt="Midtrans QRIS Sandbox" />
</p>

---

## Deskripsi Aplikasi

**VELOURA** adalah aplikasi e-commerce fashion (tas, sepatu, sandal, dan dompet) yang dirancang dengan pendekatan antarmuka mobile-first dan dijalankan melalui **Flutter Web** terintegrasi dengan **Laravel 13 REST API** serta basis data relasional **MariaDB**.

VELOURA menerapkan model bisnis **Click & Collect**: pelanggan memilih produk dan varian warna/ukuran secara daring, menyelesaikan pembayaran digital menggunakan **Dynamic QRIS (Midtrans Core API Sandbox)**, lalu mengambil barang langsung di toko fisik dengan memverifikasi **Pickup Code kriptografis (`VLR-XXXXXX`)** bersama Admin Toko.

> **Catatan Lingkungan & Status Saat Ini:**
> - Pembayaran QRIS pada versi ini berjalan pada **Midtrans Core API Sandbox ONLY** (`MIDTRANS_IS_PRODUCTION=false`) untuk pengujian dan demonstrasi lokal, bukan transaksi komersial uang sungguhan.
> - Aplikasi saat ini dijalankan dan diuji pada target **Flutter Web** (`http://localhost:8080`).
> - Permohonan Pencatatan Hak Cipta (Program Komputer) telah diajukan ke DJKI dan saat ini berstatus **menunggu persetujuan** (belum diterbitkan surat pencatatan resmi).

---

## Fitur Utama

- **Autentikasi Nyata & RBAC 3 Peran:** Login email/password (Laravel Sanctum SPA cookie + CSRF), Login/Daftar dengan **Google (Firebase Authentication)** terverifikasi kriptografis RS256 di server, Account Linking aman, serta pemisahan portal Customer dan Admin/Super Admin.
- **Katalog, Varian & Inventori Transaksional:** Pengelolaan kategori, produk, varian warna/ukuran, upload foto produk, reservasi stok 30 menit (`reserved_stock`), dan log penyesuaian stok teraudit (`stock_adjustments`).
- **Pembayaran Dynamic QRIS Tunggal:** Integrasi Midtrans Core API QRIS Sandbox, proxy gambar QRIS anti-SSRF, validasi exact hostname allowlist, rekonsiliasi status, webhook terverifikasi signature, kedaluwarsa otomatis, dan pengurangan stok fisik tepat satu kali (`inventory_committed_at`).
- **Workflow Click & Collect + Pickup Code Aman:** Generator kode pengambilan acak kriptografis (`VLR-XXXXXX`) yang disimpan sebagai hash HMAC-SHA256, validasi dua tahap anti-reuse, dan notifikasi in-app persisten.
- **Analitik Bisnis & Ekspor Laporan:** Dashboard Super Admin dengan pemisahan ketat angka **Sandbox vs Production**, grafik tren penjualan WIB (`Asia/Jakarta`), produk terlaris, snapshot inventori, ekspor **CSV (Excel-safe)** & **PDF**, pengaturan toko Click & Collect, dan log audit administratif.

---

## Dokumentasi Tampilan Aplikasi

Seluruh tangkapan layar berikut diambil langsung dari aplikasi VELOURA yang berjalan pada lingkungan pengembangan lokal (bebas data pribadi dan kredensial):

| Login Customer | Beranda Customer | Detail Produk | Checkout QRIS |
| :---: | :---: | :---: | :---: |
| ![Login Customer](docs/screenshots/01_customer_login.png) | ![Beranda Customer](docs/screenshots/02_customer_home.png) | ![Detail Produk](docs/screenshots/03_customer_product_detail.png) | ![Checkout QRIS](docs/screenshots/04_customer_checkout_qris.png) |

| Dashboard Admin Toko | Kelola Pesanan Click & Collect | Dashboard Super Admin (Sandbox) | Laporan Penjualan Super Admin |
| :---: | :---: | :---: | :---: |
| ![Dashboard Admin](docs/screenshots/05_admin_dashboard.png) | ![Kelola Pesanan](docs/screenshots/06_admin_orders.png) | ![Dashboard Super Admin](docs/screenshots/07_super_admin_dashboard.png) | ![Laporan Penjualan](docs/screenshots/08_super_admin_reports.png) |

---

## Fitur per Peran Pengguna

### Customer
- Registrasi & Login email/password, Lupa Password, serta Login/Daftar dengan Google (`veloura-13191`).
- Eksplorasi beranda, kategori (Tas, Sepatu, Sandal, Dompet), pencarian, filter, dan detail varian produk.
- Wishlist dan Keranjang Belanja persisten di MariaDB.
- Checkout Click & Collect atomik dengan perhitungan harga di server, idempotency key, dan reservasi stok 30 menit.
- Pembayaran Dynamic QRIS Midtrans Sandbox, pengecekan status pembayaran, pembatalan aman, tiket Pickup Code, riwayat pesanan, notifikasi in-app, serta edit profil.

### Admin Toko
- Dashboard operasional nyata (ringkasan produk aktif/habis, varian stok rendah, antrean pesanan, riwayat stok).
- CRUD Kategori, Produk, Varian, upload foto produk tervalidasi MIME/ukuran, dan penyesuaian stok transaksional (`lockForUpdate()`).
- Pengelolaan pesanan Click & Collect: **Tandai Siap Diambil**, **Validasi Kode Pengambilan** (rate-limited), dan **Konfirmasi Penyerahan Barang** dua tahap.
- Notifikasi operasional dan manajemen profil Admin Toko.

### Super Admin
- Dashboard bisnis dengan isolasi ketat antara transaksi **Sandbox (Simulasi)** dan **Production (Nyata)**.
- Manajemen akun Admin Toko (buat, edit, cari, nonaktifkan dengan pencabutan sesi instan, reset password sementara, dan kewajiban ganti password pertama kali).
- Monitoring pembayaran QRIS dan rekonsiliasi status Midtrans.
- Laporan penjualan berbasis zona waktu WIB (`Asia/Jakarta`), grafik tren, produk terlaris, snapshot inventori, serta ekspor **CSV** dan **PDF**.
- Pengaturan toko Click & Collect (nama toko, alamat, jam operasional, batas reservasi) dan Log Audit Administratif.

---

## Technology Stack

| Lapisan | Teknologi & Versi Terverifikasi |
| :--- | :--- |
| Frontend | Flutter `3.47.4`, Dart `3.13.3` |
| State Management & Routing | Riverpod `2.6.1`, GoRouter `15.1.2` |
| Backend REST API | Laravel `13.46.0`, PHP `8.4.28`, Composer `2.11.3` |
| Autentikasi Backend | Laravel Sanctum `4.5.0` (SPA Cookie + CSRF Protection) |
| Autentikasi Google | Firebase Authentication Web (`veloura-13191`) + Verifikasi Kriptografis RS256 Server-Side |
| Basis Data | MariaDB `10.4.32` (23 Migration, 15 Tabel Operasional, 77 Endpoint `/api/v1`) |
| Payment Gateway | Midtrans Core API Dynamic QRIS (**Sandbox ONLY**) |

---

## System Architecture

```mermaid
flowchart LR
  FW["Flutter Web\n(Riverpod + GoRouter)"] -->|"HTTP + Sanctum Cookie + CSRF"| API["Laravel 13.46 REST API\n(PHP 8.4, 77 Routes)"]
  FW -->|"Google Sign-In Popup"| FB["Firebase Authentication\n(veloura-13191)"]
  API -->|"RS256 X.509 Public Key Verify"| FB
  API -->|"Eloquent + Row Locks"| DB[("MariaDB\n(23 Migrations)")]
  API -->|"Core API QRIS (Sandbox)"| MT["Midtrans Sandbox API\n(api.sandbox.midtrans.com)"]
  MT -.->|"Webhook Signature / Get Status"| API
```

---

## Click & Collect Workflow

```mermaid
flowchart TD
  A["1. Customer pilih produk & varian"] --> B["2. Masuk keranjang & Checkout"]
  B --> C["3. Server buat Invoice VLR & reservasi stok 30 menit"]
  C --> D["4. Backend panggil Midtrans Core API QRIS Sandbox"]
  D --> E["5. Customer bayar via Midtrans Sandbox Simulator"]
  E --> F["6. Backend verifikasi settlement & kurangi stok fisik 1x"]
  F --> G["7. Admin Toko siapkan barang & klik Tandai Siap Diambil"]
  G --> H["8. Sistem terbitkan Pickup Code VLR-XXXXXX (HMAC-SHA256) + Notifikasi"]
  H --> I["9. Customer datang ke toko & tunjukkan Pickup Code"]
  I --> J["10. Admin Toko validasi kode -> Konfirmasi Serah Terima -> Pesanan Selesai"]
```

---

## Project Directory Structure

```text
VELOURA/
├── assets/                   # Aset visual & logo resmi VELOURA
├── backend/                  # Laravel 13.46 REST API (PHP 8.4)
│   ├── app/
│   │   ├── Console/Commands/ # Provisioning admin, expire orders, reconcile payments
│   │   ├── Http/Controllers/ # Controller API v1 (Auth, Product, Cart, Order, Payment, SuperAdmin)
│   │   ├── Models/           # Model Eloquent (User, Product, ProductVariant, Order, Payment, dll.)
│   │   └── Services/         # Firebase RS256, OrderReservation, Midtrans, PickupCode, Fulfillment, Analytics
│   ├── config/               # Konfigurasi Laravel, Sanctum, CORS, Services, Midtrans
│   ├── database/migrations/  # 23 migrasi basis data non-destruktif
│   ├── routes/api.php        # 77 endpoint REST API /api/v1
│   └── tests/Feature/        # Automated feature tests PHPUnit (terisolasi pada db_veloura_test)
├── docs/
│   ├── finalization/         # Laporan audit & panduan Phase 1 sampai Phase 8
│   └── screenshots/          # Tangkapan layar aplikasi aman untuk publikasi README
├── lib/
│   ├── core/                 # Konstanta, router GoRouter, tema pink-putih, layanan API & Firebase
│   ├── data/                 # Model Dart & repository REST API (Auth, Product, Cart, Order, Payment, Notification)
│   ├── features/             # Halaman UI Customer, Admin Toko, dan Super Admin
│   └── main.dart             # Entry point aplikasi Flutter
├── test/                     # Widget & unit tests Flutter
├── web/                      # Host Flutter Web
├── CHANGELOG.md              # Riwayat perubahan per fase pengembangan
└── README.md                 # Dokumentasi utama repository
```

---

## Database Setup

1. Jalankan layanan **MariaDB / MySQL** lokal melalui XAMPP (port `3306`).
2. Buat dua basis data terpisah:
   - Basis data pengembangan (misalnya `db_veloura_dev` atau `db_twinslady_dev`).
   - Basis data pengujian terisolasi (`db_veloura_test`) agar automated tests tidak pernah menyentuh data pengembangan.
3. Jangan mengimpor file dump SQL yang mengandung data pengguna asli ke repository Git.

---

## Backend Installation

Gunakan **PHP 8.4 NTS** (misalnya `C:\tools\php84\php.exe` dengan `curl.cainfo` dan `openssl.cafile` menunjuk ke `cacert.pem` yang valid) serta **Composer 2.11+**.

```powershell
$env:Path = "C:\tools\php84;C:\ProgramData\ComposerSetup\bin;$env:Path"
cd backend
composer install
copy .env.example .env
php artisan key:generate
```

Lengkapi variabel berikut pada `backend\.env` (jangan pernah commit `.env`):
- `DB_DATABASE`, `DB_USERNAME`, `DB_PASSWORD`
- `FRONTEND_URL=http://localhost:8080`
- `SANCTUM_STATEFUL_DOMAINS=localhost:8080,127.0.0.1:8080`
- `FIREBASE_PROJECT_ID=veloura-13191`
- `MIDTRANS_ENABLED=false` (ubah ke `true` setelah kredensial Sandbox diisi)
- `MIDTRANS_IS_PRODUCTION=false` (wajib tetap `false`)

Jalankan migrasi, seeder kategori, storage link, dan provisioning akun pengelola:

```powershell
php artisan migrate
php artisan db:seed --class=CategorySeeder
php artisan storage:link
php artisan veloura:create-super-admin
php artisan veloura:create-admin
```

---

## Flutter Installation

Pastikan **Flutter SDK 3.47+** dan **Google Chrome** tersedia.

```powershell
flutter pub get
flutter analyze
```

---

## Firebase Setup

- Proyek Firebase: `veloura-13191` (Authentication -> Google Sign-In enabled, Authorized Domain: `localhost`).
- Konfigurasi publik klien Web berada pada `lib/firebase_options.dart` (aman untuk klien publik; jangan pernah menyimpan file private `firebase-adminsdk-*.json` ke repository).
- Backend Laravel memverifikasi Firebase ID Token secara kriptografis menggunakan sertifikat publik X.509 resmi Google (`GooglePublicKeyFirebaseVerifier.php`).

---

## Midtrans Sandbox Setup

1. Daftar akun **Midtrans Sandbox** di dashboard Midtrans Sandbox dan aktifkan metode pembayaran **QRIS**.
2. Salin **Merchant ID**, **Server Key Sandbox**, dan **Signature Secret Key Sandbox** ke `backend\.env`:
   - `MIDTRANS_ENABLED=true`
   - `MIDTRANS_IS_PRODUCTION=false`
   - `MIDTRANS_SANDBOX_BASE_URL=https://api.sandbox.midtrans.com`
   - `MIDTRANS_MERCHANT_ID=...`
   - `MIDTRANS_SERVER_KEY=...`
   - `MIDTRANS_SIGNATURE_SECRET_KEY=...`
3. Pengujian pembayaran dilakukan melalui [Midtrans Sandbox Simulator](https://simulator.sandbox.midtrans.com/) (QRIS).

---

## Cara Menjalankan Aplikasi

Jalankan pada 3 jendela terminal PowerShell terpisah:

### Terminal 1 — Backend Laravel REST API
```powershell
$env:Path = "C:\tools\php84;C:\ProgramData\ComposerSetup\bin;$env:Path"
cd C:\xampp\htdocs\VELOURA\backend
php artisan serve --host=localhost --port=8000
```

### Terminal 2 — Laravel Scheduler
```powershell
$env:Path = "C:\tools\php84;C:\ProgramData\ComposerSetup\bin;$env:Path"
cd C:\xampp\htdocs\VELOURA\backend
php artisan schedule:work
```

### Terminal 3 — Frontend Flutter Web
```powershell
cd C:\xampp\htdocs\VELOURA
flutter run -d chrome --web-port=8080 --dart-define=VELOURA_API_BASE_URL=http://localhost:8000/api/v1
```

---

## Scheduler

`php artisan schedule:work` menjalankan tugas terjadwal berikut secara otomatis:
- **`veloura:expire-orders`**: Membatalkan pesanan yang melewati batas reservasi 30 menit dan mengembalikan `reserved_stock`.
- **`veloura:reconcile-payments`**: Merekonsiliasi status transaksi QRIS Midtrans Sandbox yang masih tertunda agar status pembayaran dan komitmen stok selalu sinkron.

---

## Testing

### Backend (PHPUnit terisolasi pada `db_veloura_test`)
```powershell
$env:Path = "C:\tools\php84;C:\ProgramData\ComposerSetup\bin;$env:Path"
cd backend
composer validate --strict
composer check-platform-reqs
composer audit
php artisan test
```

### Frontend (Flutter)
```powershell
flutter analyze
flutter test --reporter expanded
flutter build web --release --dart-define=VELOURA_API_BASE_URL=http://localhost:8000/api/v1
```

---

## Development Status

| Area Kesiapan | Status | Keterangan |
| :--- | :--- | :--- |
| **Local Demonstration Ready** | **READY** | Seluruh alur Customer, Admin Toko, Super Admin, Firebase Google Auth, dan Midtrans QRIS Sandbox telah terintegrasi dengan MariaDB. |
| **LAN Demonstration** | **MANUAL SETUP** | Memerlukan penyesuaian `APP_URL`, `SANCTUM_STATEFUL_DOMAINS`, CORS, dan `VELOURA_API_BASE_URL` (lihat `docs/finalization/13_deployment_readiness_guide.md`). |
| **Production Deployment** | **NOT READY** | Memerlukan HTTPS Production, upgrade MariaDB 10.4 ke versi LTS, konfigurasi SMTP email, live webhook publik, dan aktivasi merchant Midtrans Production resmi. |

---

## Authors & Copyright

### Pencipta
1. **Egi Rivaldi**
2. **Govin Gautama**
3. **Umi Khoriullatifah**
4. **Muhammad Farid Al Ikhsan**

### Hak Cipta & Lisensi
- Hak cipta atas program komputer **VELOURA: Aplikasi E-Commerce Fashion Berbasis Mobile dengan Sistem Click & Collect** dimiliki oleh para pencipta sesuai ketentuan peraturan perundang-undangan yang berlaku.
- Permohonan Pencatatan Hak Cipta telah diajukan ke DJKI dan saat ini sedang **menunggu persetujuan**.
- **Lisensi Publik:** Belum ada file `LICENSE` open-source yang ditetapkan pada repository ini hingga seluruh anggota tim pencipta menyepakati skema lisensi distribusi publik secara resmi. Seluruh hak dilindungi (All Rights Reserved) kecuali dinyatakan lain secara tertulis oleh para pencipta. Dependency pihak ketiga tetap tunduk pada lisensi masing-masing.
