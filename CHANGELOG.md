# Changelog — VELOURA

Seluruh perubahan penting pada proyek **VELOURA: Aplikasi E-Commerce Fashion Berbasis Mobile dengan Sistem Click & Collect** dicatat pada dokumen ini berdasarkan riwayat implementasi aktual dari Phase 1 hingga Phase 8.

> **Catatan Versi:** Milestone usulan **`v1.0.0` (Local Demonstration Milestone)** merepresentasikan kesiapan demonstrasi lokal lengkap menggunakan Flutter Web, Laravel 13 REST API, MariaDB lokal, Firebase Google Authentication, dan Midtrans Core API QRIS Sandbox. Versi ini **bukan** rilis Production komersial.

---

## [1.0.0] - 2026-12-09 (Usulan Local Demonstration Milestone)

### Phase 8 — Final Audit, Security Hardening & Release Readiness
- Audit menyeluruh source code Flutter dan Laravel, penghapusan dead code serta file backup media lokal dari Git tracking.
- Hardening `.gitignore` untuk melindungi `.env`, dump SQL, sertifikat, log, ekspor laporan, serta dokumen HKI privat.
- Hardening validasi endpoint `MidtransClient::assertSandboxReady()` menggunakan exact hostname allowlist, port HTTPS 443, penolakan userinfo, dan pemblokiran redirect 3xx disertai regression test.
- Verifikasi backup/restore basis data MariaDB serta verifikasi build `flutter build web --release`.
- Penyusunan paket dokumentasi finalisasi (`docs/finalization/10` sampai `17`), pembaruan `README.md`, dan pembuatan `CHANGELOG.md`.

### Phase 7 — Real Super Admin, Dashboard Analytics, Store Management & Sales Reports
- Menghapus seluruh data dummy dashboard Super Admin, akun Admin Toko fiktif, dan halaman laporan kosong.
- Implementasi manajemen akun Admin Toko penuh (buat, edit, cari, nonaktifkan dengan pencabutan sesi instan, reset password sementara, dan `must_change_password`).
- Dashboard analitik berbasis MariaDB dengan isolasi ketat transaksi **Sandbox** vs **Production**.
- Laporan penjualan zona waktu WIB (`Asia/Jakarta`), grafik tren harian, produk terlaris, snapshot inventori, serta ekspor berkas **CSV (Excel-safe)** dan **PDF** nyata.
- Pengaturan toko Click & Collect (`store_settings`) dan Log Audit Administratif (`admin_audit_logs`).

### Phase 6 — Real Click & Collect, Pickup Code & Notification System (+ Timeout Hotfix)
- Implementasi state machine Click & Collect penuh (`OrderFulfillmentService`) dari pesanan lunas (`processing`) -> `ready_for_pickup` -> `completed`.
- Generator Pickup Code kriptografis (`VLR-XXXXXX`) disimpan sebagai hash HMAC-SHA256 (`PickupCodeService`) dengan validasi dua tahap rate-limited dan proteksi anti-reuse.
- Sistem Notifikasi In-App nyata (`notifications`) terisolasi per akun dengan unread count, mark as read, dan mark all as read.
- Hotfix timeout halaman Notifikasi Customer melalui optimasi query dan lazy tab mounting.

### Phase 5 — Real Midtrans Core API QRIS Payment Gateway (+ QRIS & Timezone Hotfix)
- Integrasi **Midtrans Core API Dynamic QRIS (Sandbox ONLY)** melalui `MidtransClient`, `MidtransPaymentGateway`, `PaymentService`, dan `PaymentReconciliationService`.
- Proxy gambar QRIS anti-SSRF dengan validasi HTTPS, exact hostname allowlist, magic bytes gambar, dan batas ukuran 2 MB.
- Webhook Midtrans terverifikasi signature, polling status terkontrol, pembatalan/kedaluwarsa aman, dan komitmen pengurangan stok tepat satu kali (`inventory_committed_at`).
- Hotfix allowlist host Sandbox QRIS dan normalisasi timezone GMT+7 Midtrans ke UTC tanpa double-conversion.

### Phase 4 — Real Customer Transaction, Cart, Wishlist, Checkout & Stock Reservation
- Mengganti seluruh mock Cart, Wishlist, Checkout, dan Order dengan REST API Laravel + MariaDB.
- Implementasi checkout atomik (`OrderReservationService`) dengan `lockForUpdate()`, perhitungan harga di server, idempotency key, invoice `VLR-YYYYMMDD-XXXXXX`, dan reservasi stok 30 menit.
- Penonaktifan metode pembayaran lama (DANA, Virtual Account) sehingga QRIS menjadi metode tunggal transaksi baru.
- Penambahan command `veloura:expire-orders` untuk pelepasan reservasi stok kedaluwarsa.

### Phase 3 — Real Product, Category & Inventory Management
- Mengganti `MockProductRepository` dan `MockCategoryRepository` dengan integrasi REST API nyata.
- Implementasi CRUD Kategori, Produk, Varian (`product_variants`), upload foto produk tervalidasi, serta penyesuaian stok transaksional dengan riwayat `stock_adjustments`.

### Phase 2 — Real Authentication & User Management Foundation (+ Google Auth Hotfix)
- Menghapus `MockAuthRepository` dan mode login demo dari operasional aplikasi.
- Implementasi registrasi/login lokal Laravel Sanctum SPA cookie + CSRF, lupa password, dan pemisahan portal Customer vs Admin/Super Admin.
- Implementasi verifikasi kriptografis RS256 Firebase ID Token di backend (`GooglePublicKeyFirebaseVerifier`) untuk Login/Daftar Google + Account Linking aman.
- Hotfix konfigurasi CA bundle TLS (`cacert.pem`) untuk verifikasi kunci publik Google.

### Phase 1 & 1B — Backend Foundation, Database Readiness & Laravel 13 Upgrade
- Audit dan pembuatan baseline migration MariaDB non-destruktif serta isolasi database pengujian (`db_veloura_test`).
- Upgrade backend dari Laravel 9 (PHP 8.0, Sanctum 2.x, 46 security advisories) ke **Laravel 13.46.0 (PHP 8.4.28, Sanctum 4.5.0)** dengan 0 security advisories pada `composer audit`.
- Penghapusan package usang `fruitcake/laravel-cors` dan aktivasi CORS bawaan Laravel.

---

## [0.1.0] - Initial GitHub Commit (`d74c61c`)
- Prototipe awal aplikasi VELOURA (Flutter UI dengan 7 Mock Repository, Laravel 9 dengan 10+ rute awal, dan halaman laporan Super Admin kosong).
