# DOKUMEN PERANCANGAN FINAL DATABASE (MYSQL / MARIADB `db_twinslady`)
## Proyek: VELOURA (sebelumnya Twinslady Kedaton) - E-Commerce Fashion Click & Collect
**Tanggal Revisi Final:** 11 November 2026  
**Status Dokumen:** Rancangan Final Terverifikasi (Proposed Production Standard)

---

## 1. Arsitektur Relasional dan Single Source of Truth Persediaan

Skema final menetapkan **10 TABEL RELASIONAL** (9 tabel fisik existing yang disempurnakan + **1 tabel baru `product_variants`**).

### Prinsip Utama Persediaan:
1. **`product_variants.stock`:** **SATU-SATUNYA SUMBER KEBENARAN (SINGLE SOURCE OF TRUTH)** untuk jumlah persediaan fisik barang di toko fisik Twinslady Kedaton.
2. **`product_variants.reserved_stock`:** **SATU-SATUNYA SUMBER KEBENARAN** untuk jumlah barang yang sedang direservasi oleh pesanan yang belum dibayar.
3. **`payments.expired_at`:** **SATU-SATUNYA SUMBER KEBENARAN** untuk batas waktu pembayaran (Payment Expiration Window, 24 jam). Tidak diperlukan kolom redundan `orders.expired_at`.

---

## 2. Spesifikasi Tabel Baru: `product_variants`

```sql
CREATE TABLE `product_variants` (
  `id_variant` INT UNSIGNED NOT NULL AUTO_INCREMENT,
  `id_product` INT NOT NULL,
  `sku` VARCHAR(64) NOT NULL,
  `size` VARCHAR(32) NOT NULL DEFAULT 'One Size',
  `color` VARCHAR(50) NOT NULL DEFAULT 'Default',
  `stock` INT UNSIGNED NOT NULL DEFAULT 0,
  `reserved_stock` INT UNSIGNED NOT NULL DEFAULT 0,
  `is_active` TINYINT(1) NOT NULL DEFAULT 1,
  `created_at` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`id_variant`),
  UNIQUE KEY `uk_sku` (`sku`),
  UNIQUE KEY `uk_product_size_color` (`id_product`, `size`, `color`),
  KEY `idx_variants_product` (`id_product`),
  CONSTRAINT `fk_variants_product` FOREIGN KEY (`id_product`) 
    REFERENCES `products` (`id_product`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
```

### Aturan Bisnis & Constraint Persediaan
1. **Formula Ketersediaan Riil (Available Stock):**
   $$\text{available\_stock} = \text{stock} - \text{reserved\_stock}$$
2. **Batasan Konsistensi Data:**
   $$\text{stock} \ge 0, \quad \text{reserved\_stock} \ge 0, \quad \text{reserved\_stock} \le \text{stock}$$

---

## 3. Mekanisme Sinkronisasi Kolom Agregat `products.stock` Lama

Untuk memastikan tidak terjadi pertentangan dua sumber data (*dual source of truth conflict*):

1. **Status `products.stock`:** Diperlakukan secara tegas sebagai **Read-Only Summary Cache** untuk kenyamanan respons API katalog dan kompatibilitas mundur dengan UI Flutter.
2. **Larangan Keras:** **DILARANG** melakukan `UPDATE products SET stock = ...` secara langsung di alur checkout atau keranjang.
3. **Mekanisme Sinkronisasi Otomatis:**
   * Diimplementasikan melalui **Laravel Model Observer** (`ProductVariantObserver`) pada event `saved`, `updated`, dan `deleted`:
     ```php
     public function saved(ProductVariant $variant)
     {
         $totalStock = ProductVariant::where('id_product', $variant->id_product)
             ->where('is_active', 1)
             ->sum('stock');
         
         Product::where('id_product', $variant->id_product)
             ->update(['stock' => $totalStock]);
     }
     ```
   * Alternatif database native (Trigger):
     ```sql
     CREATE TRIGGER trg_sync_product_stock_after_update
     AFTER UPDATE ON product_variants FOR EACH ROW
     BEGIN
       UPDATE products 
       SET stock = (SELECT IFNULL(SUM(stock), 0) FROM product_variants WHERE id_product = NEW.id_product AND is_active = 1)
       WHERE id_product = NEW.id_product;
     END;
     ```

---

## 4. Perancangan Relasi `reserved_stock` dengan `order_items` (1 : N)

### 4.1. Pemahaman Relasi yang Benar
Satu baris varian produk (`product_variants`) memiliki relasi **1 : N** dengan baris `order_items`. Artinya, satu varian tertentu (contoh: Sepatu Heels ukuran 38 warna Pink Nude) dapat direservasi secara simultan oleh **BANYAK pesanan dari berbagai pelanggan** yang berbeda.

$$\text{variant.reserved\_stock} = \sum_{\substack{\text{order.order\_status} = \text{'menunggu\_pembayaran'} \\ \text{order\_items.id\_variant} = \text{variant.id\_variant}}} \text{order\_items.quantity}$$

### 4.2. Alur Transaksi Atomik, Idempotensi, dan Rekonsiliasi

1. **Saat Checkout Baru (Pessimistic Locking & Atomic Reservation):**
   * Transaksi database dimulai (`DB::beginTransaction()`).
   * Baris varian dikunci:
     ```sql
     SELECT id_variant, stock, reserved_stock 
     FROM product_variants 
     WHERE id_variant = ? FOR UPDATE;
     ```
   * Validasi persediaan: `IF (stock - reserved_stock) < requested_qty THEN ROLLBACK & THROW 409 Conflict`.
   * Penambahan reservasi:
     ```sql
     UPDATE product_variants 
     SET reserved_stock = reserved_stock + ? 
     WHERE id_variant = ?;
     ```
   * Buat `orders`, buat `order_items`, buat `payments` (dengan batas `payments.expired_at = NOW() + INTERVAL 24 HOUR`).

2. **Saat Pesanan Batal atau Kedaluwarsa (Atomic & Idempotent Release):**
   * Pelepasan reservasi dilindungi oleh status guard `orders.order_status = 'menunggu_pembayaran'`:
     ```sql
     -- Pelepasan idempoten dengan batas bawah nol
     UPDATE product_variants 
     SET reserved_stock = GREATEST(0, reserved_stock - ?) 
     WHERE id_variant = ?;
     ```
   * Status pesanan langsung diubah menjadi `'dibatalkan'` atau `'kedaluwarsa'`, dan status pembayaran menjadi `'rejected'` atau `'expired'` dalam satu transaksi ACID. Upaya pemanggilan berulang tidak akan melepaskan stok dua kali.

3. **Saat Pembayaran Terverifikasi Lunas (Stock Finalization):**
   * Stok fisik resmi terpotong dan reservasi dinolkan:
     ```sql
     UPDATE product_variants 
     SET stock = GREATEST(0, stock - ?),
         reserved_stock = GREATEST(0, reserved_stock - ?)
     WHERE id_variant = ?;
     ```

4. **Job Rekonsiliasi Mandiri (Self-Healing Reconciliation):**
   * Untuk mengatasi potensi *orphan reservation* akibat kegagalan server, backend scheduler menjalankan query rekonsiliasi harian:
     ```sql
     UPDATE product_variants pv
     SET pv.reserved_stock = (
       SELECT IFNULL(SUM(oi.quantity), 0)
       FROM order_items oi
       JOIN orders o ON oi.id_order = o.id_order
       WHERE oi.id_variant = pv.id_variant
         AND o.order_status = 'menunggu_pembayaran'
     );
     ```

---

## 5. Kebijakan Bisnis: Pending Verification, Expired Payment, & Idempotency

### 5.1. Kebijakan "Pending Verification" (Menunggu Verifikasi Toko)
* Ketika customer mengunggah bukti bayar, status pembayaran berubah menjadi:
  `payments.payment_status = 'pending_verification'`.
* Status pesanan tetap: `orders.order_status = 'menunggu_pembayaran'`.
* **Proteksi Reservasi:** Pesanan dengan bukti bayar yang sedang diverifikasi **TIDAK BOLEH** dibatalkan secara otomatis oleh auto-expire cron job. Sistem memberikan *grace period* peninjauan bagi kasir toko (maksimal 12 jam sejak upload).

### 5.2. Penanganan Pembayaran yang Melewati Batas Waktu (Late Payment Handling)
* Jika customer mentransfer atau mengunggah bukti bayar setelah `payments.expired_at` terlewati:
  1. Cron job telah membatalkan pesanan (`order_status = 'kedaluwarsa'`) dan melepaskan reservasi stok kembali ke toko.
  2. Ketika kasir meninjau bukti bayar yang telat, kasir **DILARANG** langsung mengubah pesanan menjadi `'diproses'` karena barang mungkin sudah dibeli pelanggan lain.
  3. Kasir diberikan 2 opsi di dashboard:
     * **Opsi A (Stok Masih Cukup):** Re-aktivasi manual dengan membuat reservasi baru.
     * **Opsi B (Stok Habis / Pelanggan Menolak):** Memproses *Refund* pengembalian dana manual ke rekening pembeli dan menandai `payment_status = 'rejected'`.

### 5.3. Idempotensi Checkout & Pembayaran
* Permintaan pembuatan pesanan wajib menyertakan header `X-Idempotency-Key` (UUIDv4).
* Backend menyimpan kunci idempotensi di tabel `payments.idempotency_key`. Jika koneksi terputus dan pengguna menekan tombol *Bayar Sekarang* berkali-kali, server mengembalikan data pesanan yang sudah dibuat tanpa membuat order baru atau memotong stok berulang.

---

## 6. Penyempurnaan Kolom pada Tabel Fisik Existing

### Tabel `orders`
* `notes` (`VARCHAR(255) NULL`): Catatan khusus dari pembeli.
* `cancel_reason` (`VARCHAR(255) NULL`): Catatan alasan pembatalan.
* `ready_at` (`DATETIME NULL`): Waktu pesanan selesai dikemas dan siap diambil.
* *(Catatan: `orders.expired_at` DITIADAKAN karena sudah dicakup oleh `payments.expired_at`)*.

### Tabel `order_items`
* `id_variant` (`INT NULL`): Foreign key ke `product_variants.id_variant` (`ON DELETE RESTRICT`). Snapshot ukuran dan warna tetap dipertahankan.

### Tabel `payments`
* `gateway_ref` (`VARCHAR(100) NULL`): Nomor referensi bank/gateway.
* `idempotency_key` (`VARCHAR(64) NULL UNIQUE`): Kunci idempoten transaksi.

### Tabel `notifications`
* `type` (`VARCHAR(50) NOT NULL DEFAULT 'general'`): Jenis notifikasi untuk deep-linking.
* `related_order_id` (`INT NULL`): Foreign key ke `orders.id_order` (`ON DELETE SET NULL`).
* `event_key` (`VARCHAR(100) NULL UNIQUE`): Kunci unik pencegah event notifikasi ganda.
