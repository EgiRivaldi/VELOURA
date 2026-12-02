-- ==============================================================================
-- DRAFT SQL MIGRATION - DO NOT EXECUTE AUTOMATICALLY (TAHAP 4A REVISI)
-- Proyek: Twinslady Kedaton - Click & Collect Fashion Store
-- Target Database: MariaDB 10.4.32 / MySQL 8.0+ (InnoDB Engine)
-- Catatan Revisi:
-- 1. payments.expired_at SUDAH ADA di database fisik, orders.expired_at ditiadakan.
-- 2. Backfill otomatis hanya untuk produk dengan 1 ukuran DAN 1 warna.
-- 3. product_variants.stock menjadi Single Source of Truth persediaan fisik.
-- ==============================================================================

-- ------------------------------------------------------------------------------
-- 1. PEMBUATAN TABEL product_variants (Single Source of Truth Stok Fisik & Reservasi)
-- ------------------------------------------------------------------------------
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

-- ------------------------------------------------------------------------------
-- 2. PENAMBAHAN ATRIBUT OPERASIONAL CLICK & COLLECT PADA TABEL EXISTING
-- ------------------------------------------------------------------------------

-- Tabel orders (tanpa expired_at)
ALTER TABLE `orders`
  ADD COLUMN IF NOT EXISTS `notes` VARCHAR(255) NULL AFTER `handled_by_admin`,
  ADD COLUMN IF NOT EXISTS `cancel_reason` VARCHAR(255) NULL AFTER `notes`,
  ADD COLUMN IF NOT EXISTS `ready_at` DATETIME NULL AFTER `order_date`,
  ADD INDEX IF NOT EXISTS `idx_orders_status` (`order_status`);

-- Tabel payments
ALTER TABLE `payments`
  ADD COLUMN IF NOT EXISTS `gateway_ref` VARCHAR(100) NULL AFTER `payment_status`,
  ADD COLUMN IF NOT EXISTS `idempotency_key` VARCHAR(64) NULL AFTER `gateway_ref`,
  ADD UNIQUE KEY IF NOT EXISTS `uk_payments_idempotency` (`idempotency_key`);

-- Tabel notifications
ALTER TABLE `notifications`
  ADD COLUMN IF NOT EXISTS `type` VARCHAR(50) NOT NULL DEFAULT 'general' AFTER `id_user`,
  ADD COLUMN IF NOT EXISTS `related_order_id` INT(11) NULL AFTER `type`,
  ADD COLUMN IF NOT EXISTS `event_key` VARCHAR(100) NULL AFTER `related_order_id`,
  ADD UNIQUE KEY IF NOT EXISTS `uk_notifications_event` (`event_key`),
  ADD INDEX IF NOT EXISTS `idx_notifications_user_read` (`id_user`, `is_read`),
  ADD CONSTRAINT `fk_notifications_order` FOREIGN KEY (`related_order_id`) 
    REFERENCES `orders` (`id_order`) ON DELETE SET NULL;

-- ------------------------------------------------------------------------------
-- 3. PENAMBAHAN RELASI OPSIONAL id_variant PADA CARTS & ORDER_ITEMS
-- ------------------------------------------------------------------------------
ALTER TABLE `carts`
  ADD COLUMN IF NOT EXISTS `id_variant` INT UNSIGNED NULL AFTER `id_product`,
  ADD CONSTRAINT `fk_carts_variant` FOREIGN KEY (`id_variant`) 
    REFERENCES `product_variants` (`id_variant`) ON DELETE SET NULL;

ALTER TABLE `order_items`
  ADD COLUMN IF NOT EXISTS `id_variant` INT UNSIGNED NULL AFTER `id_product`,
  ADD CONSTRAINT `fk_order_items_variant` FOREIGN KEY (`id_variant`) 
    REFERENCES `product_variants` (`id_variant`) ON DELETE SET NULL;

-- ------------------------------------------------------------------------------
-- 4. CONTOH QUERY DRAFT DATA BACKFILL REVISI
-- ATURAN KETAT:
-- Hanya produk yang BENAR-BENAR memiliki 1 ukuran DAN 1 warna (tanpa tanda koma)
-- yang boleh dimigrasikan stoknya secara otomatis.
-- Untuk produk multi-varian, varian dibuat dengan stock = 0 dan is_active = 0
-- dan kuantitas fisiknya wajib diverifikasi manual oleh staf toko.
-- ------------------------------------------------------------------------------
-- INSERT INTO `product_variants` (`id_product`, `sku`, `size`, `color`, `stock`, `reserved_stock`, `is_active`)
-- SELECT 
--   p.`id_product`,
--   CONCAT('TWL-PRD', p.`id_product`, '-STD'),
--   TRIM(p.`sizes`),
--   TRIM(p.`colors`),
--   p.`stock`,
--   0,
--   1
-- FROM `products` p
-- WHERE (LENGTH(p.`sizes`) - LENGTH(REPLACE(p.`sizes`, ',', ''))) = 0
--   AND (LENGTH(p.`colors`) - LENGTH(REPLACE(p.`colors`, ',', ''))) = 0
-- ON DUPLICATE KEY UPDATE `stock` = VALUES(`stock`);
