# VELOURA - PANDUAN INSTALASI & OPERASIONAL LOKAL

Dokumen ini menjelaskan langkah lengkap instalasi, konfigurasi, operasional harian, dan troubleshooting VELOURA pada lingkungan Windows lokal.

---

## 1. Konfigurasi PATH PHP 8.4 & Composer

Setiap membuka jendela Windows PowerShell baru untuk menjalankan Laravel atau Composer, arahkan PATH ke PHP 8.4 (bukan PHP 8.0 bawaan XAMPP):

```powershell
$env:Path = "C:\tools\php84;C:\ProgramData\ComposerSetup\bin;$env:Path"
php -v
composer --version
```

---

## 2. Database MariaDB (XAMPP)

1. Jalankan service **MySQL/MariaDB** pada XAMPP Control Panel (pastikan terikat ke `127.0.0.1:3306`, bukan `0.0.0.0`).
2. Database yang digunakan:
   - Development: `db_twinslady_dev`
   - Automated Testing: `db_veloura_test` (terisolasi pada `backend/.env.testing` dan `backend/phpunit.xml`)
3. Jalankan migration non-destruktif:
   ```powershell
   cd C:\xampp\htdocs\VELOURA\backend
   php artisan migrate
   php artisan migrate:status
   ```

---

## 3. Menjalankan Layanan Operasional Lokal

1. **Backend API (Port 8000)**:
   ```powershell
   $env:Path = "C:\tools\php84;C:\ProgramData\ComposerSetup\bin;$env:Path"
   cd C:\xampp\htdocs\VELOURA\backend
   php artisan serve --host=localhost --port=8000
   ```
2. **Scheduler Laravel (Terminal Terpisah)**:
   Wajib dijalankan selama demonstrasi agar `veloura:expire-orders` dan `veloura:reconcile-payments` berjalan otomatis setiap 5 menit:
   ```powershell
   $env:Path = "C:\tools\php84;C:\ProgramData\ComposerSetup\bin;$env:Path"
   cd C:\xampp\htdocs\VELOURA\backend
   & "C:\tools\php84\php.exe" artisan schedule:list
   & "C:\tools\php84\php.exe" artisan schedule:work
   ```
   > Jika scheduler tidak dijalankan, pesanan unpaid yang melewati batas waktu tidak otomatis dilepaskan reservasinya sampai Anda menjalankan `php artisan veloura:reconcile-payments` atau `php artisan veloura:expire-orders` secara manual.
3. **Frontend Flutter Web (Port 8080)**:
   ```powershell
   cd C:\xampp\htdocs\VELOURA
   flutter run -d chrome --web-port=8080
   ```

---

## 4. Menjalankan Hasil Release Build (`build/web/`)

Untuk mendemonstrasikan hasil `flutter build web --release` tanpa menjalankan mode debug:

1. Bangun release build:
   ```powershell
   cd C:\xampp\htdocs\VELOURA
   flutter build web --release --dart-define=VELOURA_API_BASE_URL=http://localhost:8000/api/v1
   ```
2. Sajikan **hanya direktori `build/web`** (jangan pernah menjadikan root repository `C:\xampp\htdocs\VELOURA` sebagai document root!) dengan static server SPA, misalnya:
   ```powershell
   npx serve -s C:\xampp\htdocs\VELOURA\build\web -l 8080
   ```
   Pastikan port `8080` tidak sedang dipakai oleh `flutter run` sebelum menjalankan `serve`.

---

## 5. Diagnostik & Troubleshooting Cepat

- **Cek konfigurasi & koneksi Midtrans Sandbox**:
  ```powershell
  php artisan veloura:check-midtrans --live
  ```
- **Rekonsiliasi pesanan Midtrans tertunda**:
  ```powershell
  php artisan veloura:reconcile-payments
  ```
- **Error `419 CSRF token mismatch` di browser**: pastikan URL frontend dan backend memakai host yang sama (`localhost:8080` dan `localhost:8000`, bukan mencampur `127.0.0.1` dengan `localhost`).
- **Perubahan `.env` tidak terbaca**: jalankan `php artisan config:clear` dan restart `php artisan serve`.
