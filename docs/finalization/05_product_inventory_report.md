# VELOURA Finalization - Phase 3: Real Product, Category & Inventory Management Report

- **Tanggal:** 2026-12-09
- **Workspace:** `C:\xampp\htdocs\VELOURA`
- **Branch:** `phase-3-product-inventory` (bercabang dari checkpoint Phase 2 `238e677`)
- **Stack Terverifikasi:** Laravel 13.46.0, PHP 8.4.28, Composer 2.11.3, MariaDB 10.4.32 (`127.0.0.1:3306`), Flutter Web & Dart SDK `^3.13.3`
- **Status Keseluruhan Phase 3:** `PARTIAL` (Backend API, migrasi MariaDB, Flutter API integration, Composer Audit, Laravel Test 47/47, dan Flutter Analyze `PASS`; `flutter test` di terminal Agent `BLOCKED` oleh proxy loopback HTTP 403 dan pengujian End-to-End browser oleh pengguna belum dieksekusi).

---

## 1. Kondisi Produk Sebelum dan Sesudah

| Aspek | Sebelum Phase 3 | Sesudah Phase 3 |
|---|---|---|
| Sumber data katalog Customer | `MockProductRepository` (13 produk hardcoded di memori) | `ApiProductRepository` -> `GET /api/v1/products` & `GET /api/v1/products/{id}` (MariaDB) |
| Sumber data kategori | `MockCategoryRepository` + array hardcoded `cat_tas..cat_dompet` di Home/Catalog/Admin | `ApiCategoryRepository` -> `GET /api/v1/categories` (MariaDB) |
| CRUD Produk Admin | In-memory (`MockProductRepository`), hilang saat refresh, tidak ada Edit Produk | Transaksional di Laravel + MariaDB (`POST/PUT/PATCH/DELETE /api/v1/admin/products`), mendukung Tambah & Edit |
| Foto Produk | Raw Base64 data URL / asset placeholder | Upload multipart biner (`JPEG`, `PNG`, `WebP`) tersimpan di `storage/app/public/products/` disajikan lewat `/api/v1/media/products/{filename}` |
| Varian & Stok | String CSV (`sizes`, `colors`) + 1 angka stok produk | Relasi `product_variants` nyata (`sku`, `size`, `color`, `stock`, `reserved_stock`, `available_stock`) + audit `stock_adjustments` |
| Rating, Ulasan & Promo Palsu | Hardcoded `rating = 4.8`, `reviewCount = 120`, banner `"Flash Sale Diskon hingga 50%"` | Dihapus dari mode operasional; rating hanya tampil jika data nyata tersedia; diskon hanya muncul jika `original_price > price` di DB |
| Fallback Mock | Aktif secara default | Dihapus dari mode operasional; error jaringan menampilkan error state + tombol `Coba Lagi` |

---

## 2. Mock Repository yang Diganti

- **`MockCategoryRepository`** (`lib/data/repositories/category_repository.dart`): diganti di mode operasional oleh **`ApiCategoryRepository`** (`lib/data/repositories/api_category_repository.dart`). Dipertahankan dengan anotasi `@visibleForTesting` khusus untuk automated tests terisolasi.
- **`MockProductRepository`** (`lib/data/repositories/product_repository.dart`): diganti di mode operasional oleh **`ApiProductRepository`** (`lib/data/repositories/api_product_repository.dart`). Dipertahankan dengan anotasi `@visibleForTesting` khusus untuk automated tests terisolasi.
- `lib/features/customer/providers/product_provider.dart` kini secara default mengembalikan `ApiCategoryRepository` dan `ApiProductRepository` memakai `apiClientProvider`.

---

## 3. Endpoint REST API

Total **32 route** terdaftar pada prefix `api/v1` (seluruh endpoint autentikasi Phase 2 tetap dipertahankan). Endpoint produk, kategori, media, dan inventori:

### Publik (Customer, Read-Only)
- `GET /api/v1/categories` - Daftar seluruh kategori aktif beserta `products_count` produk aktif.
- `GET /api/v1/categories/{id}` - Detail satu kategori.
- `GET /api/v1/products` - Katalog produk aktif (`is_available = true`) dengan validasi query `page`, `per_page` (1..50), `category_id`, `category`, `search`/`q`, `in_stock` (`true`/`false`), dan `sort_by` (`latest`, `newest`, `price_asc`, `price_desc`). Hanya mengembalikan varian aktif (`is_active = true`).
- `GET /api/v1/products/{id}` - Detail satu produk aktif (produk nonaktif mengembalikan `404`).
- `GET /api/v1/media/products/{filename}` - Menyajikan file gambar produk terunggah secara aman (`X-Content-Type-Options: nosniff`, regex filename ketat).

### Terproteksi (`auth:sanctum`, `active`, `role:admin,super_admin`)
- `GET /api/v1/admin/categories` - Daftar kategori dengan total produk.
- `POST /api/v1/admin/categories` - Tambah kategori baru (tolak duplikat case-insensitive).
- `PUT|PATCH /api/v1/admin/categories/{id}` - Perbarui kategori.
- `DELETE /api/v1/admin/categories/{id}` - Hapus kategori kosong (tolak `409 category_in_use` jika masih memiliki produk).
- `GET /api/v1/admin/products` - Daftar seluruh produk (aktif & nonaktif) + filter `category_id`, `search`, `status`, `stock_status`, `sort_by` + ringkasan nyata `summary` (`total_products`, `active_products`, `inactive_products`, `out_of_stock_products`).
- `GET /api/v1/admin/products/{id}` - Detail produk lengkap (termasuk semua varian, `has_order_history`, dan 15 riwayat `recent_stock_adjustments`).
- `POST /api/v1/admin/products` - Buat produk baru + varian secara transaksional.
- `PUT|PATCH /api/v1/admin/products/{id}` - Perbarui produk & sinkronisasi varian secara transaksional (lindungi varian bereservasi & varian dengan `order_items`).
- `PATCH /api/v1/admin/products/{id}/status` - Aktifkan / nonaktifkan produk secara aman (`is_available`).
- `DELETE /api/v1/admin/products/{id}` - Penonaktifan aman; menolak `409 product_has_history` jika produk memiliki `order_items` atau `reserved_stock > 0`.
- `POST /api/v1/admin/uploads/product-image` - Upload foto produk standalone (multipart field `image`).
- `POST /api/v1/admin/products/{id}/image` - Upload & ganti foto produk tertentu (hapus file lama hanya setelah DB commit).
- `POST /api/v1/admin/variants/{id}/adjust-stock` - Penyesuaian stok varian transaksional dengan `lockForUpdate()`, `expected_stock` optimistic concurrency check, validasi `new_stock >= reserved_stock`, dan audit `stock_adjustments`.

---

## 4. Struktur Database

### Backup Sebelum Perubahan
- File backup terverifikasi: `database/backup_db_twinslady_dev_pre_phase3.sql` (62.222 bytes, `-- Dump completed on 2026-12-09 11:49:44`, tidak masuk Git via `.gitignore`).

### Audit Tabel Aktual (`db_twinslady_dev`)
- **`categories`**: 4 baris (`1=Tas`, `2=Sepatu`, `3=Sandal`, `4=Dompet`).
- **`products`**: 8 baris produk seed awal (ID 1..8, seluruhnya memakai `assets/images/placeholder_*.png`). Sesuai aturan keselamatan data, produk seed existing ini **tidak dihapus atau ditimpa tanpa persetujuan pengguna**.
- **`product_variants`**: 29 baris varian dengan relasi FK ke `products.id_product`, unique `(id_product, size, color)` (`uk_product_size_color`), unique `sku` (`uk_sku`), kolom `stock` dan `reserved_stock` bertipe `unsignedInteger`.
- **`order_items`**: 0 baris pada database development saat audit.
- **`stock_adjustments`** *(baru)*: mencatat audit perubahan stok (`id_adjustment`, `id_product`, `id_variant`, `adjusted_by`, `previous_stock`, `new_stock`, `delta`, `reason`, `created_at`).

---

## 5. Migration yang Ditambahkan

- `backend/database/migrations/2026_12_09_000004_add_phase3_inventory_and_product_columns.php`
  - Sifat: **Non-destruktif** (memeriksa `Schema::hasColumn` dan `Schema::hasTable`).
  - Menambahkan kolom `original_price` (`integer NULL`) dan `created_at` (`dateTime NULL`) pada `products`.
  - Membuat tabel `stock_adjustments` dengan foreign key ke `products(id_product)`, `product_variants(id_variant)`, dan `users(id_user) ON DELETE SET NULL`.
- Status migrasi: Seluruh **19 migrasi** berstatus `[Ran]` pada `db_twinslady_dev` dan `db_veloura_test`.
- Seeder tambahan: `backend/database/seeders/CategorySeeder.php` (idempotent menggunakan `firstOrCreate`, hanya memastikan 4 kategori utama tanpa membuat produk/transaksi demo).

---

## 6. Implementasi Kategori

- Kategori dimuat langsung dari tabel `categories` melalui `GET /api/v1/categories`.
- `CategorySeeder` telah diverifikasi idempotent (menjalankan ulang tidak membuat kategori duplikat maupun produk demo).
- Admin dapat menambah/mengedit/menghapus kategori kosong melalui endpoint `/api/v1/admin/categories` dan dialog tambah kategori pada halaman `Kelola Produk`.
- Tidak ada lagi daftar ID kategori hardcoded (`cat_tas`, `cat_sepatu`, `cat_sandal`, `cat_dompet`) pada mode operasional Customer maupun Admin.

---

## 7. Implementasi CRUD Produk

- Halaman `AddProductScreen` kini mendukung **Tambah Produk Baru** (`/admin/add-product`) dan **Edit Produk** (`/admin/edit-product/:id`).
- Seluruh nominal harga menggunakan tipe bilangan bulat rupiah (`integer`) tanpa floating-point.
- Validasi backend (`StoreProductRequest` & `UpdateProductRequest`) memastikan:
  - `product_name` wajib diisi (minimal 2 karakter).
  - `id_category` valid di tabel `categories`.
  - `price` bilangan bulat `>= 0`.
  - `original_price` (opsional) harus `> price`.
  - `stock` bilangan bulat `>= 0`.
  - `sku` unik secara global di `product_variants` (otomatis dibuat unik jika dikosongkan).
  - Kombinasi `(size, color)` tidak duplikat dalam satu produk.

---

## 8. Implementasi Upload Foto

- Upload menggunakan HTTP multipart nyata (`ApiClient.postMultipart`) dengan CSRF cookie & header `X-XSRF-TOKEN` pada Flutter Web (dan Bearer token pada non-web).
- `DeviceImagePicker.pickImageFile()` membaca binary bytes asli (`JPEG`/`PNG`/`WebP`) tanpa menyimpan base64 ke database.
- File tersimpan di `backend/storage/app/public/products/prod_<uuid>.<ext>` menggunakan nama file yang dibuat server.
- Foto dilayani melalui `GET /api/v1/media/products/{filename}` yang tercakup CORS `api/*`, sehingga aman dari keterbatasan symlink Windows di XAMPP dan tampil penuh pada Flutter Web tanpa mengekspos folder backend atau `.env`.
- Saat mengganti foto produk, file lama hanya dihapus setelah transaksi database berhasil commit dan tidak direferensikan produk lain; jika penyimpanan DB gagal, file baru dibersihkan otomatis.

---

## 9. Pengelolaan Varian

- Setiap produk menyimpan variannya di tabel `product_variants` (`id_variant`, `sku`, `size`, `color`, `stock`, `reserved_stock`, `is_active`).
- Form Admin menyediakan editor varian dinamis (tambah/hapus varian, quick-add warna, edit ukuran, SKU opsional, dan stok per varian).
- Halaman Detail Produk Customer memakai varian aktif dari database untuk menghitung dan menampilkan ketersediaan stok spesifik per kombinasi warna & ukuran.

---

## 10. Pengelolaan Stok

- Formula inventori dipertahankan konsisten: `Available Stock = Physical Stock - Reserved Stock`.
- Endpoint `POST /api/v1/admin/variants/{id}/adjust-stock` berjalan di dalam `DB::transaction()` dengan row lock `ProductVariant::where(...)->lockForUpdate()`.
- Mendukung optimistic concurrency check via `expected_stock`: jika dua Admin mengubah stok bersamaan, permintaan dengan snapshot usang ditolak dengan `HTTP 409 (stock_conflict)` agar mencegah lost update.
- Menolak `new_stock < 0` (`422`) dan `new_stock < reserved_stock` (`422 below_reserved_stock`).
- Setiap perubahan stok menyinkronkan agregat `products.stock` dan mencatat baris audit di `stock_adjustments` (`adjusted_by`, `previous_stock`, `new_stock`, `delta`, `reason`, `created_at`).
- Flutter tidak lagi mengurangi stok secara independen di sisi klien pada mode API.

---

## 11. Mekanisme Penonaktifan Produk

- Produk yang memiliki relasi `order_items` atau `reserved_stock > 0` **tidak dapat dihapus secara destruktif** (`DELETE /api/v1/admin/products/{id}` mengembalikan `409 product_has_history` dan mempertahankan baris produk, varian, serta foto).
- Penonaktifan dilakukan secara aman melalui `PATCH /api/v1/admin/products/{id}/status` (`is_available = false`).
- Produk nonaktif tidak tampil pada katalog maupun detail Customer (`GET /api/v1/products/{id}` mengembalikan `404`), namun tetap muncul dan dapat diaktifkan kembali di halaman `Kelola Produk` Admin.

---

## 12. Integrasi Customer

- `CustomerHomePage`: kategori pilihan dinamis dari `categoriesListProvider`, produk terbaru & koleksi tersedia dari `ApiProductRepository`, pencarian beranda terhubung ke `GET /api/v1/products?search=...`, banner diperbarui menjadi akurat tanpa klaim `"Flash Sale Diskon hingga 50%"`, serta dilengkapi error state + tombol `Coba Lagi` dan empty state.
- `CustomerCategoriesPage`: chip kategori dinamis dari MariaDB, filter `Stok Tersedia` (`in_stock=true`), dan sorting `Terbaru`, `Harga: Termurah`, `Harga: Termahal`.
- `ProductCardItem`: tidak lagi menampilkan rating bintang palsu `4.8`; menampilkan info stok nyata dan badge diskon hanya jika `originalPrice > price` nyata.
- `ProductDetailScreen`: menyembunyikan blok rating/ulasan palsu ketika null, menampilkan stok nyata per kombinasi warna/ukuran varian aktif, serta membatasi kuantitas terhadap `availableStock` varian terpilih.

---

## 13. Integrasi Admin Toko

- `AdminProductsPage`: terhubung ke `GET /api/v1/admin/products`, menampilkan ringkasan nyata (`Produk Aktif`, `Stok Habis`, `Nonaktif`), filter kategori dinamis, filter status (`Semua Status`, `Aktif`, `Nonaktif`), tombol `Edit Produk`, dialog `Sesuaikan Stok Varian` (pilih varian, lihat reservasi/tersedia, isi alasan audit, kirim `expected_stock`), tombol `Aktifkan / Nonaktifkan`, serta dialog `Tambah Kategori`.
- `AddProductScreen`: mendukung Tambah & Edit produk, upload foto multipart nyata, manajemen varian, dan menampilkan pesan error validasi/jaringan asli dari backend.
- Setelah operasi CRUD berhasil, provider Customer (`filteredProductsProvider`, `latestProductsProvider`, `recommendedProductsProvider`, `homeSearchResultsProvider`, `categoriesListProvider`, `productDetailProvider`) langsung di-invalidate agar data terbaru tampil saat katalog dimuat ulang.

---

## 14. Status Isolasi Data Dummy

- **PASS:** Tidak ada fallback otomatis ke `MockProductRepository` atau `MockCategoryRepository` pada mode operasional.
- Fake rating (`4.7-4.9`), fake review count, dan klaim banner `"Flash Sale Diskon hingga 50%"` telah dihapus dari tampilan operasional.
- Statistik transaksi pada Dashboard Admin Toko dan Super Admin tetap terisolasi dari data pesanan dummy (dari Phase 2) hingga Phase 4 (Cart & Checkout) dan Phase 5 (Payment) diimplementasikan.
- Catatan database: `db_twinslady_dev` masih menyimpan 8 produk seed awal dari setup awal (ID 1..8) yang dibiarkan utuh sesuai instruksi keselamatan data.

---

## 15. Keamanan Upload

- Validasi berlapis pada `UploadProductImageRequest` dan `AdminProductController`:
  1. Validasi ekstensi & ukuran maksimum `5 MB` (`jpg`, `jpeg`, `png`, `webp`).
  2. Pemeriksaan MIME konten biner aktual via `finfo_buffer(FILEINFO_MIME_TYPE)`.
  3. Verifikasi struktur & dimensi gambar via `getimagesizefromstring()` (`1x1` hingga `8000x8000`, hanya `IMAGETYPE_JPEG`, `IMAGETYPE_PNG`, `IMAGETYPE_WEBP`).
  4. Penolakan eksplisit terhadap skrip PHP bertopeng `.jpg`, file `.svg`, dan file teks/executable (`422`).
  5. Nama file sepenuhnya di-generate server (`prod_<uuid>.<ext>`), tidak pernah menggunakan nama file klien.
  6. Endpoint media menolak karakter traversal dan menyertakan header `X-Content-Type-Options: nosniff`.

---

## 16. Otorisasi Endpoint

- Seluruh endpoint `/api/v1/admin/*` dilindungi middleware berlapis `['auth:sanctum', 'active', 'role:admin,super_admin']`.
- Guest tanpa sesi menerima `401 Unauthorized`.
- Customer terautentikasi menerima `403 Forbidden`.
- Akun nonaktif ditolak oleh middleware `active`.
- Role diverifikasi sepenuhnya di backend berdasarkan record user database, bukan dari input Flutter.

---

## 17. Composer Security Audit

- `composer validate --strict`: **PASS** (`./composer.json is valid`)
- `composer check-platform-reqs`: **PASS** (16/16 terpenuhi pada PHP 8.4.28)
- `composer audit`: **PASS** (`No security vulnerability advisories found.` - 0 advisory)

---

## 18. Hasil Laravel Test

- **Status:** **PASS**
- **Perintah:** `php artisan test` (pada `db_veloura_test` yang terisolasi)
- **Hasil:** **47 passed (317 assertions), 0 failed** dalam 5.89s.
  - Seluruh 38 test sebelumnya (Auth, RBAC, Firebase Google Auth, Health, Security, Schema, Catalog) tetap `PASS`.
  - 9 test suite baru pada `ProductInventoryManagementTest` (mencakup seluruh 22 skenario Section 17: kategori nyata, idempotensi seeder, produk aktif/nonaktif, pagination/search/filter/in-stock, CRUD Admin + persistensi, upload gambar valid + rotasi/hapus gambar lama pasca-commit, penolakan PHP/SVG/traversal, guard Guest 401 & Customer 403, penolakan harga/stok negatif & varian/SKU duplikat, penyesuaian stok + audit `stock_adjustments`, proteksi `reserved_stock`, konflik konkurensi `409 stock_conflict`, proteksi hard-delete produk bersejarah `409 product_has_history`, serta CRUD kategori) seluruhnya `PASS`.

---

## 19. Hasil Flutter Analyze

- **Status:** **PASS**
- **Perintah:** `flutter analyze --no-pub`
- **Hasil:** `No issues found! (ran in 12.7s)`

---

## 20. Hasil Flutter Test

- **Status:** **BLOCKED** (kendala lingkungan proxy loopback terminal Agent, bukan kegagalan kode aplikasi).
- **Bukti error aktual:**
  `WebSocketException: Connection to 'http://127.0.0.1:63093#' was not upgraded to websocket, HTTP status code: 403` saat `flutter test` mencoba menghubungkan VM Service listener lokal melalui proxy lingkungan Agent.
- **Tindakan verifikasi manual oleh pengguna** (jalankan di Windows PowerShell lokal tanpa proxy Agent):
  ```powershell
  cd C:\xampp\htdocs\VELOURA
  flutter test --reporter expanded
  ```

---

## 21. Hasil Pengujian End-to-End

- **Status:** **PARTIAL** (seluruh kontrak REST API, otorisasi, upload, stok, dan persistensi MariaDB telah diverifikasi melalui 47 automated feature tests; pengujian browser nyata oleh pengguna dengan server Laravel lokal & Flutter Web masih perlu dijalankan mengikuti panduan di Bagian 24).
- Pengujian autentikasi Google sebelumnya tidak diubah dan seluruh test Firebase verifier tetap `PASS`.

---

## 22. Daftar File yang Dibuat dan Diubah

### File Baru (Backend)
- `backend/database/migrations/2026_12_09_000004_add_phase3_inventory_and_product_columns.php`
- `backend/database/seeders/CategorySeeder.php`
- `backend/app/Models/StockAdjustment.php`
- `backend/app/Http/Resources/Api/V1/CategoryResource.php`
- `backend/app/Http/Resources/Api/V1/ProductVariantResource.php`
- `backend/app/Http/Resources/Api/V1/StockAdjustmentResource.php`
- `backend/app/Http/Resources/Api/V1/ProductResource.php`
- `backend/app/Http/Requests/Api/V1/StoreProductRequest.php`
- `backend/app/Http/Requests/Api/V1/UpdateProductRequest.php`
- `backend/app/Http/Requests/Api/V1/UploadProductImageRequest.php`
- `backend/app/Http/Requests/Api/V1/AdjustVariantStockRequest.php`
- `backend/app/Http/Requests/Api/V1/StoreCategoryRequest.php`
- `backend/app/Http/Requests/Api/V1/UpdateCategoryRequest.php`
- `backend/app/Http/Controllers/Api/V1/ProductMediaController.php`
- `backend/app/Http/Controllers/Api/V1/AdminProductController.php`
- `backend/app/Http/Controllers/Api/V1/AdminCategoryController.php`
- `backend/tests/Feature/ProductInventoryManagementTest.php`

### File Diubah (Backend)
- `backend/app/Models/Product.php`
- `backend/app/Models/ProductVariant.php`
- `backend/app/Http/Controllers/Api/V1/CategoryController.php`
- `backend/app/Http/Controllers/Api/V1/ProductController.php`
- `backend/routes/api.php`

### File Baru (Flutter)
- `lib/core/services/picked_device_image.dart`
- `lib/data/models/product_variant_model.dart`
- `lib/data/repositories/api_category_repository.dart`
- `lib/data/repositories/api_product_repository.dart`
- `docs/finalization/05_product_inventory_report.md`

### File Diubah (Flutter & Tests)
- `lib/core/network/api_client.dart`
- `lib/core/router/app_router.dart`
- `lib/core/services/device_image_picker.dart`
- `lib/core/services/device_image_picker_web.dart`
- `lib/core/services/device_image_picker_stub.dart`
- `lib/data/models/category_model.dart`
- `lib/data/models/product_model.dart`
- `lib/data/repositories/category_repository.dart`
- `lib/data/repositories/product_repository.dart`
- `lib/features/customer/providers/product_provider.dart`
- `lib/features/customer/widgets/product_card_item.dart`
- `lib/features/customer/customer_home_page.dart`
- `lib/features/customer/customer_categories_page.dart`
- `lib/features/customer/product_detail_screen.dart`
- `lib/features/admin/providers/admin_product_provider.dart`
- `lib/features/admin/add_product_screen.dart`
- `lib/features/admin/admin_products_page.dart`
- `test/admin_products_test.dart`
- `test/audit_and_fixes_tahap2_test.dart`
- `test/customer_screens_widget_test.dart`
- `test/home_glass_search_test.dart`
- `test/product_catalog_test.dart`

---

## 23. Kendala yang Masih Ditemukan

1. **Flutter Test di Terminal Agent (`BLOCKED`):** Proxy loopback lingkungan Agent mengembalikan HTTP 403 ke WebSocket test listener Flutter (`127.0.0.1`). Tidak terjadi di Windows PowerShell lokal pengguna.
2. **Data Seed Awal pada `db_twinslady_dev`:** Masih terdapat 8 produk seed awal dengan path gambar placeholder (`assets/images/placeholder_*.png`). Keputusan untuk mempertahankan, menonaktifkan, atau membersihkannya sepenuhnya menunggu persetujuan pengguna.
3. **Upload Multi-Foto:** Schema tabel `products` saat ini mendukung satu kolom `image_url` (foto utama). Jika dibutuhkan galeri multi-foto per produk di masa depan, diperlukan tabel tambahan `product_images` pada fase lanjutan.
4. **Fitur di Luar Cakupan Phase 3:** Keranjang belanja, wishlist, checkout, pesanan, dan pembayaran QRIS Midtrans masih belum dihubungkan ke backend (akan dikerjakan pada Phase 4 & Phase 5).

---

## 24. Tindakan Manual Pengguna & Panduan Uji End-to-End

### A. Jalankan Flutter Test di Windows PowerShell Lokal
```powershell
cd C:\xampp\htdocs\VELOURA
flutter test --reporter expanded
```

### B. Pastikan Server Laravel Lokal Memuat Route & Migrasi Terbaru
Jika server Laravel Anda sudah berjalan di terminal PowerShell lokal (`127.0.0.1:8000`), jalankan clear cache route/config lalu mulai ulang server jika perlu:
```powershell
$env:Path = "C:\tools\php84;C:\ProgramData\ComposerSetup\bin;$env:Path"
cd C:\xampp\htdocs\VELOURA\backend
php artisan optimize:clear
php artisan serve --host=127.0.0.1 --port=8000
```
*(Pastikan hanya satu proses server pada port 8000 yang aktif).*

### C. Jalankan Flutter Web di Terminal PowerShell Terpisah
```powershell
cd C:\xampp\htdocs\VELOURA
flutter run -d web-server --web-port=8080 --dart-define=VELOURA_API_BASE_URL=http://localhost:8000/api/v1
```

### D. Skenario Pengujian Manual End-to-End

**Admin Toko:**
1. Login melalui `/admin-login` menggunakan akun Admin Toko / Super Admin resmi.
2. Buka tab **Produk** (`Kelola Produk`) dan periksa ringkasan `Produk Aktif`, `Stok Habis`, `Nonaktif`.
3. Tekan **Tambah Produk**, unggah 1 foto nyata (`JPEG`/`PNG`/`WebP`), pilih kategori (mis. `Tas`), beri nama bertanda uji (mis. `[UJI] Veloura Mini Bag`), isi harga, tambahkan minimal 2 varian warna/ukuran dan stok, lalu klik **Simpan & Publikasikan Produk**.
4. Periksa tabel `products`, `product_variants`, dan `stock_adjustments` di phpMyAdmin (`db_twinslady_dev`) untuk memastikan data tersimpan permanen.
5. Tekan ikon **Edit Produk** pada produk uji tersebut, ubah harga, lalu simpan.
6. Tekan badge stok pada kartu produk uji, ubah stok salah satu varian dengan alasan penyesuaian (mis. `Uji opname Phase 3`), lalu cek baris baru di tabel `stock_adjustments`.
7. Tekan ikon **Nonaktifkan Produk** (ikon mata coret) setelah pengujian Customer selesai agar produk uji tidak tampil di katalog publik.

**Customer:**
1. Login menggunakan akun Customer resmi (email/password atau Google Sign-In).
2. Buka **Beranda** dan periksa kategori pilihan, produk terbaru, dan pencarian beranda.
3. Buka **Katalog & Kategori**, cari produk `[UJI] Veloura Mini Bag`, uji filter kategori, filter `Stok Tersedia`, dan pengurutan harga.
4. Periksa foto unggahan Admin tampil dengan benar dan harga sesuai pembaruan Admin.
5. Buka **Detail Produk**, pilih varian warna & ukuran, dan pastikan jumlah stok yang ditampilkan sesuai stok varian di MariaDB (tanpa rating palsu).
6. Refresh browser (`F5`) dan pastikan data tetap termuat konsisten dari MariaDB.
7. Setelah Admin menonaktifkan produk uji, refresh katalog Customer dan pastikan produk uji tidak lagi muncul.

---

## 25. Status Kesiapan Phase 4

- **Fondasi Backend & Inventori untuk Phase 4 (Cart, Checkout & Click & Collect Order):** **SIAP (`PASS`)**
  - Tabel `products`, `product_variants` (termasuk `stock` & `reserved_stock`), `stock_adjustments`, serta `categories` telah selaras dengan Laravel 13 + MariaDB.
  - Mekanisme locking (`lockForUpdate()`), proteksi `reserved_stock`, dan pemisahan `available_stock = stock - reserved_stock` sudah siap digunakan oleh alur reservasi checkout Phase 4 dan konfirmasi pembayaran Midtrans Phase 5.
- **Prasyarat Sebelum Melanjutkan ke Phase 4:** Pengguna memverifikasi `flutter test --reporter expanded` di PowerShell lokal dan menyelesaikan uji manual End-to-End Admin + Customer di atas.
