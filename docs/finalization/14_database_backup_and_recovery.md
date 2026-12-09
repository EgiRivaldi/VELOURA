# VELOURA - DATABASE BACKUP, RECOVERY & MARIADB UPGRADE PLAN

Tanggal Verifikasi: 9 Desember 2026

---

## 1. Backup Final Phase 8 (Terverifikasi)

| Artefak | Lokasi (Gitignored) | Ukuran | Status |
| :--- | :--- | :--- | :--- |
| SQL Dump `db_twinslady_dev` | `database/backup_db_twinslady_dev_phase8_final.sql` | `107.626 bytes` | **PASS** |
| Arsip Foto Produk Laravel | `database/backup_storage_products_phase8.zip` | `177.833 bytes` | **PASS** |

- **Penting tentang `APP_KEY`**: Simpan nilai `APP_KEY` dari `backend/.env` secara terpisah dan aman di password manager. Nilai ini digunakan untuk mendekripsi kolom `orders.pickup_code_encrypted` dan memverifikasi HMAC `orders.pickup_code_hash`. **Jangan** menjalankan `php artisan key:generate` pada instalasi existing yang sudah memiliki data transaksi.

---

## 2. Hasil Uji Restore Terisolasi (PASS)

Pengujian restore dilakukan pada database disposable terisolasi **`db_veloura_restore_verify`** (tanpa menyentuh `db_twinslady_dev` maupun `db_veloura_test`, tanpa scheduler/webhook aktif):

| Tabel | `db_twinslady_dev` | `db_veloura_restore_verify` | Cocok |
| :--- | :---: | :---: | :---: |
| `users` | 11 | 11 | **PASS** |
| `products` | 9 | 9 | **PASS** |
| `product_variants` | 30 | 30 | **PASS** |
| `orders` | 2 | 2 | **PASS** |
| `payments` | 2 | 2 | **PASS** |
| `notifications` | 1 | 1 | **PASS** |
| `migrations` | 23 | 23 | **PASS** |

Setelah verifikasi selesai, `db_veloura_restore_verify` langsung dihapus (`RESTORE_VERIFY_CLEANUP_OK`).

---

## 3. Rencana Upgrade MariaDB (Sebelum Production)

- Versi aktual di XAMPP lokal: **`10.4.32-MariaDB`** (seri 10.4 telah melewati End-of-Life / EOL per https://mariadb.org/about/).
- Jangan melakukan upgrade in-place XAMPP secara otomatis pada laptop development.
- **Rencana Migrasi Pra-Production**:
  1. Siapkan server/managed database **MariaDB 11.4 LTS** (atau MariaDB LTS terbaru yang didukung penuh).
  2. Ekspor backup logis dengan `mysqldump --routines --triggers --single-transaction`.
  3. Impor ke MariaDB LTS baru dan jalankan `php artisan migrate:status` + `php artisan test` pada staging sebelum cutover.
