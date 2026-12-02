# RANCANGAN MIGRASI DATABASE NON-DESTRUKTIF (REVISI FINAL)
## Proyek: VELOURA (sebelumnya Twinslady Kedaton) - E-Commerce Fashion Click & Collect
**Tanggal Revisi:** 11 November 2026  
**Status:** DRAFT RANCANGAN (HANYA DOKUMEN DAN DRAFT KODE — TIDAK DIJALANKAN PADA TAHAP 4A)  
**Target Engine:** MariaDB 10.4.32 / MySQL 8.0+ (InnoDB)

---

## 1. Prinsip Utama Migrasi Non-Destruktif

1. **Zero Data Loss & Zero Table Drop:** Dilarang menggunakan `DROP TABLE` atau `TRUNCATE` pada tabel existing `users`, `categories`, `products`, `carts`, `orders`, `order_items`, `payment_methods`, `payments`, dan `notifications`.
2. **Preservasi Backward Compatibility:** Kolom lama `products.stock`, `products.sizes`, dan `products.colors` **tidak dihapus** agar kode Flutter Tahap 1, 2, dan 3 tetap berfungsi.
3. **Pemberlakuan `payments.expired_at` Existing:** Kolom `payments.expired_at` sudah ada secara fisik; migrasi **TIDAK PERLU** menambahkan kolom redundan `orders.expired_at`.
4. **Strategi Backfill Ketat Tanpa Asumsi Kategori:** Migrasi otomatis stok **hanya boleh** untuk produk dengan tepat satu varian tunggal.

---

## 2. Prosedur Pencadangan (Backup) Wajib

Sebelum menjalankan migrasi di lingkungan staging atau produksi:

```bash
# Perintah cadangan fisik lengkap MariaDB
mysqldump -u root -p db_twinslady --single-transaction --quick --lock-tables=false > backup_db_twinslady_pre_migration.sql

# Verifikasi keberhasilan file cadangan
dir backup_db_twinslady_pre_migration.sql
```

---

## 3. Eksekusi Migrasi Bertahap (5 Fase)

```mermaid
flowchart TD
    A["Fase 0: Full Database Backup"] --> B["Fase 1: Pembuatan Tabel product_variants"]
    B --> C["Fase 2: Penambahan Kolom Operasional Click & Collect"]
    C --> D["Fase 3: Backfill Data Master Produk Lama"]
    D --> E["Fase 4: Penambahan Relasi id_variant pada carts & order_items"]
    E --> F["Fase 5: Verifikasi Integritas Relasional & Rekonsiliasi"]
```

---

### Fase 1: Pembuatan Tabel `product_variants`
* **Tujuan:** Menyediakan wadah terstruktur untuk spesifikasi SKU, ukuran, warna, stok fisik, dan stok reservasi.
* **Tindakan SQL:**
  ```sql
  CREATE TABLE IF NOT EXISTS `product_variants` (
    `id_variant` INT UNSIGNED NOT NULL AUTO_INCREMENT,
    `id_product` INT(11) NOT NULL,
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
* **Rollback:** `DROP TABLE IF EXISTS product_variants;`

---

### Fase 2: Penambahan Kolom Operasional pada Tabel Existing
* **Tindakan SQL:**
  ```sql
  -- 1. Penambahan kolom audit pada orders (tanpa expired_at karena sudah ada di payments)
  ALTER TABLE `orders`
    ADD COLUMN IF NOT EXISTS `notes` VARCHAR(255) NULL AFTER `handled_by_admin`,
    ADD COLUMN IF NOT EXISTS `cancel_reason` VARCHAR(255) NULL AFTER `notes`,
    ADD COLUMN IF NOT EXISTS `ready_at` DATETIME NULL AFTER `order_date`,
    ADD INDEX IF NOT EXISTS `idx_orders_status` (`order_status`);

  -- 2. Penambahan kolom integrasi pada payments
  ALTER TABLE `payments`
    ADD COLUMN IF NOT EXISTS `gateway_ref` VARCHAR(100) NULL AFTER `payment_status`,
    ADD COLUMN IF NOT EXISTS `idempotency_key` VARCHAR(64) NULL AFTER `gateway_ref`,
    ADD UNIQUE KEY IF NOT EXISTS `uk_payments_idempotency` (`idempotency_key`);

  -- 3. Penambahan kolom deep-linking pada notifications
  ALTER TABLE `notifications`
    ADD COLUMN IF NOT EXISTS `type` VARCHAR(50) NOT NULL DEFAULT 'general' AFTER `id_user`,
    ADD COLUMN IF NOT EXISTS `related_order_id` INT(11) NULL AFTER `type`,
    ADD COLUMN IF NOT EXISTS `event_key` VARCHAR(100) NULL AFTER `related_order_id`,
    ADD UNIQUE KEY IF NOT EXISTS `uk_notifications_event` (`event_key`),
    ADD INDEX IF NOT EXISTS `idx_notifications_user_read` (`id_user`, `is_read`),
    ADD CONSTRAINT `fk_notifications_order` FOREIGN KEY (`related_order_id`) 
      REFERENCES `orders` (`id_order`) ON DELETE SET NULL;
  ```
* **Rollback:**
  ```sql
  ALTER TABLE `notifications` DROP FOREIGN KEY `fk_notifications_order`, DROP COLUMN `event_key`, DROP COLUMN `related_order_id`, DROP COLUMN `type`;
  ALTER TABLE `payments` DROP KEY `uk_payments_idempotency`, DROP COLUMN `idempotency_key`, DROP COLUMN `gateway_ref`;
  ALTER TABLE `orders` DROP COLUMN `ready_at`, DROP COLUMN `cancel_reason`, DROP COLUMN `notes`;
  ```

---

### Fase 3: Strategi Backfill Data Produk Lama ke `product_variants`

#### Aturan Ketat Tata Kelola Data:
1. **Aturan 1 (Produk Varian Tunggal - Otomatis):**
   * HANYA jika suatu produk memenuhi syarat:
     `LENGTH(sizes) - LENGTH(REPLACE(sizes, ',', '')) = 0` (Hanya 1 ukuran) **DAN**  
     `LENGTH(colors) - LENGTH(REPLACE(colors, ',', '')) = 0` (Hanya 1 warna).
   * Nilai stok fisik pada `product_variants.stock` diisi penuh dari `products.stock`, dan `is_active = 1`.
   * SKU di-generate: `CONCAT('TWL-PRD', id_product, '-STD')`.
2. **Aturan 2 (Produk Multi-Ukuran atau Multi-Warna - Wajib Verifikasi Manual):**
   * Jika suatu produk memiliki koma pada ukuran atau koma pada warna (apapun kategorinya, baik Tas, Dompet, Sepatu, maupun Sandal):
   * **DILARANG KERAS MEMBAGI ATAU MENGALOKASIKAN STOK SECARA OTOMATIS.**
   * Skrip migrasi mendaftarkan seluruh kombinasi varian dengan nilai:
     `stock = 0`, `reserved_stock = 0`, dan `is_active = 0` (Nonaktif sementara).
   * Diterbitkan daftar *"Draft Verifikasi Stok Fisik"* untuk dihitung dan diisi kuantitas aktualnya oleh staf Admin Toko melalui antarmuka web admin sebelum varian diaktifkan untuk dijual.

---

### Fase 4: Penambahan Kolom Relasi `id_variant` pada `carts` & `order_items`
* **Tindakan SQL:**
  ```sql
  ALTER TABLE `carts`
    ADD COLUMN IF NOT EXISTS `id_variant` INT UNSIGNED NULL AFTER `id_product`,
    ADD CONSTRAINT `fk_carts_variant` FOREIGN KEY (`id_variant`) 
      REFERENCES `product_variants` (`id_variant`) ON DELETE SET NULL;

  ALTER TABLE `order_items`
    ADD COLUMN IF NOT EXISTS `id_variant` INT UNSIGNED NULL AFTER `id_product`,
    ADD CONSTRAINT `fk_order_items_variant` FOREIGN KEY (`id_variant`) 
      REFERENCES `product_variants` (`id_variant`) ON DELETE SET NULL;
  ```
* **Keterangan:** Dibuat `NULL` dengan aksi `ON DELETE SET NULL` agar seluruh data transaksi lama tetap utuh tanpa pelanggaran integritas referensial.

---

## 4. Checklist Persetujuan Pengguna

Sebelum eksekusi migrasi di Tahap 4B kelak:
* [ ] Persetujuan pembuatan tabel baru `product_variants`.
* [ ] Persetujuan pengosongan stok awal (`stock = 0`, `is_active = 0`) untuk seluruh produk multi-varian hingga diverifikasi manual oleh staf toko.
* [ ] Persetujuan format penomoran SKU baku.
* [ ] Persetujuan penggunaan `payments.expired_at` tunggal sebagai batas waktu bayar 24 jam.
