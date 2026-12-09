# VELOURA - SKENARIO DEMONSTRASI END-TO-END (28 LANGKAH)

Skenario ini menggunakan **Midtrans Core API Sandbox Simulator** (bukan transaksi uang sungguhan) dan membuktikan seluruh fitur Customer, Admin Toko, dan Super Admin secara terintegrasi.

---

## Persiapan Sebelum Demo
1. Pastikan MariaDB XAMPP aktif (`127.0.0.1:3306`) dan Apache XAMPP nonaktif.
2. Jalankan 3 terminal PowerShell:
   - Backend: `php artisan serve --host=localhost --port=8000`
   - Scheduler: `& "C:\tools\php84\php.exe" artisan schedule:work`
   - Frontend: `flutter run -d chrome --web-port=8080` (atau `npx serve -s build\web -l 8080`)
3. Pastikan `MIDTRANS_ENABLED=true` dan `MIDTRANS_IS_PRODUCTION=false` di `backend/.env`.

---

## Tahap 1: Admin Toko Menyiapkan Produk
1. Login sebagai **Admin Toko** melalui portal Admin.
2. Buka tab **Produk** -> tambah atau pilih produk uji.
3. Pastikan foto, warna, ukuran, harga (IDR), dan stok fisik (mis. `10`) tersimpan.

## Tahap 2: Customer Belanja & Bayar QRIS Sandbox
4. Buka sesi browser Incognito -> registrasi atau login sebagai **Customer** (email/password atau **Lanjutkan dengan Google**).
5. Buka **Beranda / Katalog** dan pilih produk uji.
6. Tambahkan produk ke **Wishlist**, lalu masukkan varian yang diinginkan ke **Keranjang**.
7. Buka **Keranjang** -> klik **Checkout** -> periksa ringkasan harga server-side & info toko Click & Collect -> klik **Buat Pesanan**.
8. Verifikasi Invoice `VLR-...` terbentuk dan **QRIS dinamis** tampil dengan banner `MODE SANDBOX` dan batas waktu dalam **WIB**.
9. Klik **"Salin URL QRIS untuk Midtrans Simulator"**.
10. Buka https://simulator.sandbox.midtrans.com/openapi/qris/index -> tempel URL -> klik **Scan QR** -> selesaikan hingga **Settlement**.
11. Kembali ke VELOURA -> tunggu polling (12 detik) atau klik **"Cek Status Pembayaran"** -> pastikan status menjadi **Pembayaran QRIS Lunas / Diproses**.

## Tahap 3: Admin Toko & Customer Click & Collect
12. Kembali ke sesi **Admin Toko** -> buka tab **Pesanan** -> temukan pesanan berstatus `PAID` (`SANDBOX`, `Diproses`).
13. Klik **"Tandai Siap Diambil"** -> status berubah menjadi **Siap Diambil**.
14. Kembali ke sesi **Customer** -> buka tab **Notifikasi** -> pastikan notifikasi **"Pesanan Siap Diambil di Toko"** muncul (tanpa kode mentah).
15. Klik notifikasi -> buka **Detail Pesanan** -> klik **"Buka Tiket Pengambilan (Pickup Code)"** -> salin kode `VLR-XXXXXX`.
16. Kembali ke sesi **Admin Toko** -> masukkan kode `VLR-XXXXXX` pada **Validasi Kode Pengambilan** -> klik **Validasi**.
17. Periksa ringkasan barang pada sheet konfirmasi -> klik **"Konfirmasi Penyerahan Barang (Selesai)"** -> status menjadi **Selesai**.
18. Uji validasi ulang kode `VLR-XXXXXX` yang sama -> pastikan sistem menolak (anti-reuse).
19. Periksa stok varian -> pastikan stok fisik berkurang tepat 1x (saat settlement, tidak berkurang lagi saat pickup).

## Tahap 4: Super Admin Dashboard, Laporan & Ekspor
20. Login sebagai **Super Admin** melalui portal Admin.
21. Buka **Dashboard Super Admin** -> periksa angka nyata MariaDB; pastikan `Production` = `Rp 0` dan transaksi uji tercatat pada `Sandbox`.
22. Buka tab **Laporan** -> pilih `SANDBOX` -> periksa grafik tren, produk terlaris, snapshot inventori, dan tabel transaksi.
23. Klik **Ekspor CSV** dan **Ekspor PDF** -> buka kedua file untuk memverifikasi nominal, periode WIB, dan label `SANDBOX`.
24. Ganti filter ke `PRODUCTION` -> pastikan pendapatan Production tetap `Rp 0`.
25. Buka tab **Profil** -> **Pengaturan Toko** & **Log Audit Administratif** -> pastikan aktivitas ekspor & pengelolaan tercatat rapi.
