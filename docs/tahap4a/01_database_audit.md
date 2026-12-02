# DOKUMEN AUDIT DATABASE EXISTING (MYSQL / MARIADB `db_twinslady`)
## Proyek: VELOURA (sebelumnya Twinslady Kedaton) - E-Commerce Fashion Click & Collect
**Tanggal Audit & Revisi:** 11 November 2026  
**Status Koneksi Fisik Database:** **TERVERIFIKASI FISIK (MariaDB 10.4.32 / XAMPP port 3306 aktif).**  
**Metode Audit:** Kueri Inspeksi Read-Only (`SHOW TABLES`, `DESCRIBE`, `SHOW CREATE TABLE`). Dilarang keras melakukan operasi DDL/DML destruktif.  
**Auditor:** Senior Database Architect & Software Quality Assurance.

---

## 1. Ringkasan Eksekutif Hasil Verifikasi Fisik Database

Berdasarkan inspeksi langsung secara *Read-Only* pada server database MariaDB 10.4.32 di `C:\xampp\mysql\bin\mysql.exe`, database `db_twinslady` telah terverifikasi memiliki **9 tabel fisik** dengan konfigurasi storage engine `InnoDB` dan collation `utf8mb4_general_ci`.

### 9 Tabel Fisik Terverifikasi:
1. `users` (16 kolom, PK `id_user`)
2. `categories` (4 kolom, PK `id_category`)
3. `products` (11 kolom, PK `id_product`)
4. `carts` (7 kolom, PK `id_cart`)
5. `orders` (11 kolom, PK `id_order`)
6. `order_items` (7 kolom, PK `id_order_item`)
7. `payment_methods` (7 kolom, PK `id_payment_method`)
8. `payments` (9 kolom, PK `id_payment`)
9. `notifications` (6 kolom, PK `id_notification`)

---

## 2. Analisis Rinci dan Koreksi Temuan Lapangan

### 2.1. Tabel `payments` — Koreksi Status Kolom `expired_at`
* **Spesifikasi Fisik Terverifikasi:** `id_payment` (INT AI PK), `id_order` (INT FK), `id_payment_method` (INT FK), `payment_code` (VARCHAR 255), `proof_image_url` (TEXT NULL), `amount_to_pay` (INT), `payment_status` (VARCHAR 30 DEFAULT 'Unpaid'), `paid_at` (DATETIME NULL), **`expired_at` (DATETIME NOT NULL)**.
* **Koreksi Audit (Penting):** Laporan audit sebelumnya keliru menyebutkan sistem tidak memiliki batas kedaluwarsa. **Faktanya, kolom `payments.expired_at` SUDAH ADA dan bertipe `DATETIME NOT NULL`**.
* **Keputusan Desain:** Batas waktu pembayaran (aturan 24 jam) **cukup mengandalkan `payments.expired_at`** sebagai *Single Source of Truth*. Kolom redundan `orders.expired_at` **TIDAK DIPERLUKAN** pada tahap MVP untuk mencegah desinkronisasi timestamp antar tabel.

### 2.2. Tabel `products` — Ketiadaan Granularitas Varian (CRITICAL)
* **Spesifikasi Fisik Terverifikasi:** `id_product` (INT AI PK), `id_category` (INT FK), `product_name` (VARCHAR 150), `price` (INT), `stock` (INT DEFAULT 0), `sizes` (VARCHAR 100), `colors` (VARCHAR 100), `description` (TEXT NULL), `image_url` (TEXT NULL), `is_available` (TINYINT 1 DEFAULT 1), `updated_at` (DATETIME).
* **Temuan Kritis (Pelanggaran 1NF):** Kolom `sizes` dan `colors` menyimpan string berpemisah koma. Persediaan toko hanya dicatat global pada `products.stock`. Sistem tidak dapat melacak sisa stok untuk ukuran 38 warna Pink Nude secara independen dari ukuran 36 warna Hitam.
* **Risiko Bisnis:** *Overselling* barang fisik di toko Kedaton yang berujung pada kekecewaan pelanggan saat datang mengambil pesanan.

### 2.3. Tabel `orders` — Audit Trail Click & Collect
* **Spesifikasi Fisik Terverifikasi:** `id_order` (INT AI PK), `invoice_number` (VARCHAR 50 UNIQUE), `id_user` (INT FK), `subtotal_price` (INT), `admin_fee` (INT DEFAULT 0), `grand_total` (INT), `pickup_code` (VARCHAR 15 UNIQUE NULL), `order_status` (VARCHAR 30 DEFAULT 'Menunggu Pembayaran'), `handled_by_admin` (INT FK NULL), `order_date` (DATETIME), `picked_up_at` (DATETIME NULL).
* **Temuan:** Skema belum memiliki `ready_at` (penanda barang selesai dikemas) dan `cancel_reason` (alasan pesanan dibatalkan). `pickup_code` sudah memiliki constraint `UNIQUE`, namun membutuhkan mekanisme pembangkitan CSPRNG berentropi tinggi di backend.

### 2.4. Tabel `order_items` — Hubungan Reservasi Varian
* **Spesifikasi Fisik Terverifikasi:** `id_order_item` (INT AI PK), `id_order` (INT FK), `id_product` (INT FK), `selected_size` (VARCHAR 20), `selected_color` (VARCHAR 50), `quantity` (INT), `price_at_purchase` (INT).
* **Koreksi Relasi:** Satu varian fisik produk dapat dipesan oleh **BANYAK pesanan pelanggan (`1 : N`)**, bukan relasi 1:1. Snapshot `selected_size` dan `selected_color` tetap wajib dipertahankan sebagai arsip historis transaksi sekalipun master varian kelak dimodifikasi.

### 2.5. Tabel `users`, `categories`, `carts`, `payment_methods`, `notifications`
* `users`: Memiliki 16 kolom dengan unique constraint pada `provider_uid`, `username`, `email`, dan `phone_number`. Password bertipe VARCHAR(255) siap menampung hash Bcrypt/Argon2.
* `carts`: Menggunakan `id_cart` (INT AI PK) dengan foreign key ke `users` dan `products`. Memerlukan relasi `id_variant` opsional.
* `payment_methods`: Ramping dan sudah memuat `admin_fee` serta `method_type`.
* `notifications`: Memerlukan kolom `type` dan `related_order_id` agar aplikasi Flutter dapat melakukan *deep linking*.

---

## 3. Matriks Klasifikasi Temuan Audit (Revisi Terverifikasi)

| ID Temuan | Tabel Terdampak | Masalah / Temuan Teknis | Klasifikasi Risiko | Dampak Terhadap Bisnis / Sistem |
| :--- | :--- | :--- | :--- | :--- |
| **AUD-01** | `products` | Stok hanya dicatat global per produk; ukuran dan warna berupa string non-atomik (Pelanggaran 1NF). | **CRITICAL** | Terjadi *overselling* varian ukuran/warna tertentu di rak toko fisik. |
| **AUD-02** | `products`, `orders` | Tidak ada kolom `reserved_stock` fisik untuk menampung pesanan yang sedang menunggu pembayaran. | **CRITICAL** | Multi-user checkout secara bersamaan memicu *race condition* dan perebutan barang fisik. |
| **AUD-03** | `orders` | Belum ada kolom waktu barang siap (`ready_at`) dan alasan pembatalan (`cancel_reason`). | **HIGH** | Kasir tidak dapat mencatat histori pengemasan barang dan alasan penolakan pesanan. |
| **AUD-04** | `orders` | `pickup_code` belum memiliki mekanisme pembatasan percobaan salah (*rate limiting* / anti brute-force). | **HIGH** | Potensi tebakan kode jika panjang karakter terlalu pendek tanpa delay keamanan di API. |
| **AUD-05** | `carts` | Belum ada composite unique constraint pada kombinasi item pengguna. | **MEDIUM** | Duplikasi baris item keranjang jika user menambah item yang sama berulang kali. |
| **AUD-06** | `notifications` | Belum ada kolom `type` dan `related_order_id`. | **MEDIUM** | Notifikasi transaksi tidak dapat langsung membuka rincian pesanan terkait saat di-tap. |
| **AUD-07** | `payments` | Format `payment_status` awal menggunakan string konvensional `'Unpaid'`. | **LOW** | Perlu standardisasi state machine menjadi lowercase/kategori baku (`unpaid`, `pending_verification`, `paid`, `rejected`, `expired`). |

---

## 4. Evaluasi Normalisasi (1NF, 2NF, 3NF)

1. **1NF:** Tabel `products` gagal 1NF karena `sizes` dan `colors` menyimpan multi-nilai. Solusi: Pemisahan ke tabel `product_variants`.
2. **2NF:** Seluruh tabel telah memenuhi 2NF karena menggunakan surrogate key INT AI.
3. **3NF:** Memenuhi 3NF dengan catatan penyimpanan `grand_total` pada `orders` merupakan *controlled denormalization* finansial standar industri.
