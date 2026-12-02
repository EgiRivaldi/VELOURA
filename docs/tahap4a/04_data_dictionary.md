# KAMUS DATA (DATA DICTIONARY) - VELOURA
## Database: `db_twinslady` (MySQL / MariaDB 10.4.32, identitas aplikasi aktif: VELOURA)
**Tanggal Revisi:** 11 November 2026  
**Status:** Terverifikasi Fisik Lapangan & Proposed Schema  
**Standar Karakter:** `utf8mb4` | **Collation:** `utf8mb4_general_ci` | **Engine:** `InnoDB`

---

## 1. Tabel: `users` (Existing Terverifikasi)
Menyimpan data otentikasi dan profil pengguna untuk 3 role (`super_admin`, `admin`, `customer`).

| Nama Kolom | Tipe Data Fisik | Nullable | Default | Kunci / Indeks | Deskripsi Fungsional |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `id_user` | INT(11) | NO | AUTO_INCREMENT | PK | ID unik pengguna |
| `auth_provider` | VARCHAR(20) | NO | 'manual' | - | Metode autentikasi ('manual', 'google', 'phone') |
| `provider_uid` | VARCHAR(150) | YES | NULL | UNIQUE | UID unik dari penyedia OAuth eksternal |
| `username` | VARCHAR(50) | YES | NULL | UNIQUE | Username login opsional |
| `email` | VARCHAR(100) | YES | NULL | UNIQUE | Alamat email pengguna untuk invoice |
| `phone_number` | VARCHAR(20) | YES | NULL | UNIQUE | Nomor telepon format E.164 (+62...) |
| `password` | VARCHAR(255) | YES | NULL | - | Hash kata sandi (Bcrypt / Argon2id) |
| `full_name` | VARCHAR(100) | NO | - | - | Nama lengkap pengguna |
| `role` | VARCHAR(20) | NO | 'customer' | INDEX | Role sistem: 'super_admin', 'admin', 'customer' |
| `profile_photo`| TEXT | YES | NULL | - | URL / path foto profil |
| `instagram_url`| VARCHAR(150) | YES | NULL | - | Akun Instagram opsional |
| `tiktok_url` | VARCHAR(150) | YES | NULL | - | Akun TikTok opsional |
| `facebook_url` | VARCHAR(150) | YES | NULL | - | Akun Facebook opsional |
| `bio` | TEXT | YES | NULL | - | Biografi ringkas pengguna |
| `created_by` | INT(11) | YES | NULL | FK | ID Super Admin yang mendaftarkan admin toko |
| `created_at` | DATETIME | YES | CURRENT_TIMESTAMP | - | Waktu pendaftaran akun |

---

## 2. Tabel: `categories` (Existing Terverifikasi)
Master 4 kategori fashion wanita (Tas, Sepatu, Sandal, Dompet).

| Nama Kolom | Tipe Data Fisik | Nullable | Default | Kunci / Indeks | Deskripsi Fungsional |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `id_category` | INT(11) | NO | AUTO_INCREMENT | PK | ID unik kategori |
| `category_name`| VARCHAR(50) | NO | - | - | Nama kategori |
| `icon_url` | VARCHAR(255) | YES | NULL | - | Path aset ikon SVG/PNG |
| `description` | TEXT | YES | NULL | - | Deskripsi display kategori |

---

## 3. Tabel: `products` (Existing Terverifikasi)
Master katalog produk toko.

| Nama Kolom | Tipe Data Fisik | Nullable | Default | Kunci / Indeks | Deskripsi Fungsional |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `id_product` | INT(11) | NO | AUTO_INCREMENT | PK | ID unik produk |
| `id_category` | INT(11) | NO | - | FK | Relasi ke `categories.id_category` |
| `product_name` | VARCHAR(150) | NO | - | - | Nama produk fashion |
| `price` | INT(11) | NO | - | - | Harga jual Rupiah |
| `stock` | INT(11) | NO | 0 | - | **Cache Agregat** (Total stok seluruh varian aktif) |
| `sizes` | VARCHAR(100) | NO | - | - | String arsip backward-compatibility |
| `colors` | VARCHAR(100) | NO | - | - | String arsip backward-compatibility |
| `description` | TEXT | YES | NULL | - | Deskripsi detail barang |
| `image_url` | TEXT | YES | NULL | - | Foto utama produk |
| `is_available` | TINYINT(1) | NO | 1 | - | Flag display katalog (1 = Aktif, 0 = Nonaktif) |
| `updated_at` | DATETIME | YES | CURRENT_TIMESTAMP | - | Waktu terakhir pembaruan data |

---

## 4. Tabel Baru: `product_variants` (Proposed SSoT)
**Satu-satunya Sumber Kebenaran Persediaan Stok Fisik & Reservasi**.

| Nama Kolom | Tipe Data Usulan | Nullable | Default | Kunci / Indeks | Deskripsi Fungsional |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `id_variant` | INT UNSIGNED | NO | AUTO_INCREMENT | PK | ID unik baris varian produk |
| `id_product` | INT(11) | NO | - | FK | Relasi ke `products.id_product` (CASCADE) |
| `sku` | VARCHAR(64) | NO | - | UNIQUE | Kode SKU unik barang fisik |
| `size` | VARCHAR(32) | NO | 'One Size' | - | Ukuran spesifik barang |
| `color` | VARCHAR(50) | NO | 'Default' | - | Warna spesifik barang |
| `stock` | INT UNSIGNED | NO | 0 | - | **Stok Fisik SSoT** di rak toko |
| `reserved_stock`| INT UNSIGNED| NO | 0 | - | **Stok Tereservasi SSoT** oleh pesanan unpaid |
| `is_active` | TINYINT(1) | NO | 1 | - | Flag status penjualan varian |
| `created_at` | DATETIME | NO | CURRENT_TIMESTAMP | - | Waktu varian didaftarkan |
| `updated_at` | DATETIME | NO | CURRENT_TIMESTAMP | - | Waktu data varian diperbarui |

*Constraint Tambahan:* `UNIQUE KEY uk_product_size_color (id_product, size, color)`.

---

## 5. Tabel: `carts` (Existing + Kolom Usulan)
Keranjang belanja pengguna aktif.

| Nama Kolom | Tipe Data Fisik | Nullable | Default | Kunci / Indeks | Deskripsi Fungsional |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `id_cart` | INT(11) | NO | AUTO_INCREMENT | PK | ID unik item keranjang |
| `id_user` | INT(11) | NO | - | FK | Pemilik keranjang (`users.id_user`) |
| `id_product` | INT(11) | NO | - | FK | Produk yang dimasukkan |
| `id_variant` | INT UNSIGNED | YES | NULL | FK *(Usulan)* | Relasi ke varian spesifik (SET NULL) |
| `selected_size`| VARCHAR(20) | NO | - | - | Pilihan ukuran saat ke keranjang |
| `selected_color`| VARCHAR(50) | NO | - | - | Pilihan warna saat ke keranjang |
| `quantity` | INT(11) | NO | 1 | - | Jumlah item yang diinginkan |
| `added_at` | DATETIME | YES | CURRENT_TIMESTAMP | - | Waktu dimasukkan ke keranjang |

---

## 6. Tabel: `orders` (Existing + Kolom Usulan)
Header transaksi Click & Collect.

| Nama Kolom | Tipe Data Fisik | Nullable | Default | Kunci / Indeks | Deskripsi Fungsional |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `id_order` | INT(11) | NO | AUTO_INCREMENT | PK | ID unik pesanan |
| `invoice_number`| VARCHAR(50) | NO | - | UNIQUE | Nomor invoice resmi (TWL-YYYYMMDD-XXXX) |
| `id_user` | INT(11) | NO | - | FK | Customer pembeli |
| `subtotal_price`| INT(11) | NO | - | - | Total belanja sebelum biaya admin |
| `admin_fee` | INT(11) | NO | 0 | - | Biaya admin metode pembayaran |
| `grand_total` | INT(11) | NO | - | - | Total tagihan (subtotal + admin_fee) |
| `pickup_code` | VARCHAR(15) | YES | NULL | UNIQUE | Kode penukaran fisik di toko (CSPRNG) |
| `order_status` | VARCHAR(30) | NO | 'Menunggu Pembayaran' | INDEX | Status operasional pesanan |
| `handled_by_admin`| INT(11) | YES | NULL | FK | ID kasir penyerah barang |
| `order_date` | DATETIME | YES | CURRENT_TIMESTAMP | - | Waktu pesanan dibuat |
| `ready_at` | DATETIME | YES | NULL | *(Usulan)* | Waktu barang selesai dikemas |
| `picked_up_at` | DATETIME | YES | NULL | - | Waktu barang diserahkan ke customer |
| `notes` | VARCHAR(255) | YES | NULL | *(Usulan)* | Catatan pembeli |
| `cancel_reason`| VARCHAR(255) | YES | NULL | *(Usulan)* | Alasan pesanan dibatalkan / expired |

---

## 7. Tabel: `order_items` (Existing + Kolom Usulan)
Snapshot rincian barang per pesanan.

| Nama Kolom | Tipe Data Fisik | Nullable | Default | Kunci / Indeks | Deskripsi Fungsional |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `id_order_item`| INT(11) | NO | AUTO_INCREMENT | PK | ID unik item pesanan |
| `id_order` | INT(11) | NO | - | FK | Relasi ke `orders.id_order` (CASCADE) |
| `id_product` | INT(11) | NO | - | FK | Master produk (CASCADE) |
| `id_variant` | INT UNSIGNED | YES | NULL | FK *(Usulan)* | Relasi ke varian spesifik (SET NULL) |
| `selected_size`| VARCHAR(20) | NO | - | - | **Snapshot Ukuran Historis** |
| `selected_color`| VARCHAR(50) | NO | - | - | **Snapshot Warna Historis** |
| `quantity` | INT(11) | NO | - | - | Jumlah unit barang yang dibeli |
| `price_at_purchase`| INT(11) | NO | - | - | **Snapshot Harga Historis** per unit |

---

## 8. Tabel: `payment_methods` (Existing Terverifikasi)
Kanal pembayaran yang didukung.

| Nama Kolom | Tipe Data Fisik | Nullable | Default | Kunci / Indeks | Deskripsi Fungsional |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `id_payment_method`| INT(11) | NO | AUTO_INCREMENT | PK | ID unik kanal |
| `method_name` | VARCHAR(50) | NO | - | - | Nama kanal (QRIS, DANA, BCA VA, dll.) |
| `method_type` | VARCHAR(30) | NO | - | - | Jenis kanal ('qris', 'ewallet', 'bank_transfer') |
| `bank_code` | VARCHAR(20) | YES | NULL | - | Kode bank identifikasi |
| `admin_fee` | INT(11) | NO | 0 | - | Biaya admin dalam Rupiah |
| `logo_url` | VARCHAR(255) | YES | NULL | - | Path logo representatif |
| `is_active` | TINYINT(1) | NO | 1 | - | Status aktif kanal pembayaran |

---

## 9. Tabel: `payments` (Existing Terverifikasi + Usulan)
Rekaman status keuangan dan batas kedaluwarsa pembayaran.

| Nama Kolom | Tipe Data Fisik | Nullable | Default | Kunci / Indeks | Deskripsi Fungsional |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `id_payment` | INT(11) | NO | AUTO_INCREMENT | PK | ID unik transaksi pembayaran |
| `id_order` | INT(11) | NO | - | FK | Relasi ke `orders.id_order` (CASCADE) |
| `id_payment_method`| INT(11) | NO | - | FK | Relasi ke kanal pembayaran |
| `payment_code` | VARCHAR(255) | NO | - | - | Nomor Virtual Account / kode transaksi |
| `proof_image_url`| TEXT | YES | NULL | - | URL bukti transfer pembayaran |
| `amount_to_pay`| INT(11) | NO | - | - | Nominal tagihan wajib bayar |
| `payment_status`| VARCHAR(30) | NO | 'Unpaid' | INDEX | Status dana ('unpaid', 'pending_verification', 'paid', dll.) |
| `paid_at` | DATETIME | YES | NULL | - | Waktu pembayaran terkonfirmasi |
| `expired_at` | DATETIME | NO | - | INDEX | **Payment Expiration Window SSoT (24 Jam)** |
| `gateway_ref` | VARCHAR(100) | YES | NULL | *(Usulan)* | Nomor transaksi unik payment gateway |
| `idempotency_key`| VARCHAR(64) | YES | NULL | UNIQUE *(Usulan)*| Kunci idempoten transaksi pembayaran |

---

## 10. Tabel: `notifications` (Existing + Usulan)
Pusat pesan notifikasi pengguna.

| Nama Kolom | Tipe Data Fisik | Nullable | Default | Kunci / Indeks | Deskripsi Fungsional |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `id_notification`| INT(11) | NO | AUTO_INCREMENT | PK | ID unik notifikasi |
| `id_user` | INT(11) | NO | - | FK | Penerima notifikasi |
| `type` | VARCHAR(50) | NO | 'general' | INDEX *(Usulan)* | Jenis notifikasi untuk deep-linking Flutter |
| `related_order_id`| INT(11) | YES | NULL | FK *(Usulan)* | ID pesanan terkait |
| `event_key` | VARCHAR(100) | YES | NULL | UNIQUE *(Usulan)*| Pencegah duplikasi pesan notifikasi |
| `title` | VARCHAR(100) | NO | - | - | Judul pesan |
| `message` | TEXT | NO | - | - | Isi pesan |
| `is_read` | TINYINT(1) | NO | 0 | - | Status baca (0 = Unread, 1 = Read) |
| `created_at` | DATETIME | YES | CURRENT_TIMESTAMP | - | Waktu notifikasi dibuat |
