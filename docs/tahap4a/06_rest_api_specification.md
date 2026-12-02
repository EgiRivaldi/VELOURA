# SPESIFIKASI KONTRAK REST API - VELOURA (sebelumnya Twinslady Kedaton)
## Framework Rekomendasi: Laravel 11.x (Sanctum Authentication)
**Base URL:** `/api/v1`  
**Format Komunikasi:** `application/json`  
**Standar Keamanan:** Bearer Token (Laravel Sanctum), Role-Based Access Control (RBAC).  
**Prinsip Keamanan Absolut:** Customer **TIDAK PERNAH** memiliki izin mengubah status pembayaran menjadi `'paid'` secara mandiri. Verifikasi keuangan hanya dapat dilakukan oleh kasir/admin berwenang atau webhook payment gateway resmi.

---

## 1. Standar Respons JSON API

### 1.1. Respons Sukses
```json
{
  "status": "success",
  "message": "Operasi berhasil dieksekusi.",
  "data": { ... }
}
```

### 1.2. Respons Error
```json
{
  "status": "error",
  "message": "Pesan deskripsi kesalahan.",
  "errors": {
    "field_name": [
      "Detail pesan validasi error."
    ]
  }
}
```

---

## 2. Kelompok Endpoint: Autentikasi (`/auth`)

* `POST /api/v1/auth/register`: Pendaftaran customer baru (validasi email unik, password min 8 karakter). Mengembalikan objek user dan bearer token Sanctum.
* `POST /api/v1/auth/login`: Otentikasi customer/admin/super_admin via email dan password.
* `GET /api/v1/auth/me`: Mengambil data profil user yang sedang login beserta role-nya.
* `POST /api/v1/auth/logout`: Mencabut (*revoke*) token akses yang aktif.

---

## 3. Kelompok Endpoint: Katalog Produk (`/categories` & `/products`)

* `GET /api/v1/categories`: Mengambil 4 kategori utama (Tas, Sepatu, Sandal, Dompet).
* `GET /api/v1/products`: Mengambil daftar produk aktif dengan dukungan filter:
  * `category_id`: Filter ID kategori.
  * `search`: Pencarian nama atau deskripsi.
  * `sort_by`: `price_asc`, `price_desc`, `popular`.
  * Eager loading: Mengikutsertakan relasi `variants` (menampilkan `id_variant`, `size`, `color`, `stock`, `available_stock`).
* `GET /api/v1/products/{id}`: Detail lengkap produk tunggal beserta seluruh varian aktifnya.

---

## 4. Kelompok Endpoint: Keranjang Belanja (`/cart`)

* `GET /api/v1/cart`: Mengambil keranjang belanja milik user yang terotentikasi.
* `POST /api/v1/cart/items`: Menambahkan barang ke keranjang belanja:
  * Request Body: `id_product`, `id_variant`, `selected_size`, `selected_color`, `quantity`.
  * Idempoten: Jika item dengan kombinasi varian yang sama sudah ada di keranjang user, kuantitas akan di-*increment* otomatis.
* `PATCH /api/v1/cart/items/{id}`: Memperbarui kuantitas barang di keranjang.
* `DELETE /api/v1/cart/items/{id}`: Menghapus item dari keranjang belanja.

---

## 5. Kelompok Endpoint: Pesanan & Checkout (`/orders`)

### 5.1. Buat Pesanan Baru (Checkout Atomik & Idempoten)
* **Method & Path:** `POST /api/v1/orders`
* **Role Diizinkan:** `customer`
* **Header Wajib:** `X-Idempotency-Key: <UUIDv4>`
* **Request Body:**
  ```json
  {
    "items": [
      {
        "id_product": 1,
        "id_variant": 1,
        "selected_size": "One Size",
        "selected_color": "Pink Nude",
        "quantity": 2
      }
    ],
    "id_payment_method": 1,
    "notes": "Pesanan Click & Collect hadiah ulang tahun."
  }
  ```
* **Alur Eksekusi Database ACID di Backend:**
  1. `DB::beginTransaction()`
  2. Cek apakah `X-Idempotency-Key` sudah pernah diproses. Jika ada, kembalikan respons order sebelumnya tanpa membuat pesanan baru (*Idempotency Guard*).
  3. Kunci baris varian secara urut: `SELECT ... FOR UPDATE ORDER BY id_variant ASC`.
  4. Validasi persediaan: `IF (stock - reserved_stock) < quantity THEN ROLLBACK & THROW 409 Conflict`.
  5. Tambahkan kuantitas tereservasi: `UPDATE product_variants SET reserved_stock = reserved_stock + quantity`.
  6. Buat baris pada `orders` (status: `'menunggu_pembayaran'`, `pickup_code`: NULL).
  7. Buat baris pada `order_items` dengan mengunci snapshot harga, ukuran, dan warna historis.
  8. Buat baris pada `payments` (status: `'unpaid'`, `expired_at`: `NOW() + INTERVAL 24 HOUR`, `idempotency_key`: UUID).
  9. Bersihkan item terkait dari keranjang pengguna.
  10. `DB::commit()`
* **Respons Sukses (HTTP 201 Created):**
  ```json
  {
    "status": "success",
    "message": "Pesanan berhasil dibuat. Silakan selesaikan pembayaran sebelum batas waktu.",
    "data": {
      "id_order": 15,
      "invoice_number": "TWL-20261111-0015",
      "order_status": "menunggu_pembayaran",
      "subtotal_price": 498000,
      "admin_fee": 750,
      "grand_total": 498750,
      "pickup_code": null,
      "payment": {
        "id_payment": 15,
        "payment_code": "SIM-849201",
        "amount_to_pay": 498750,
        "payment_status": "unpaid",
        "expired_at": "2026-11-12T15:30:00+07:00"
      }
    }
  }
  ```

---

### 5.2. Riwayat dan Detail Pesanan
* `GET /api/v1/orders`: Daftar riwayat pesanan (terisolasi per customer, atau seluruhnya untuk staf toko).
* `GET /api/v1/orders/{id}`: Detail pesanan:
  * **Proteksi BOLA / URL Tampering:** Jika customer mencoba membuka pesanan yang bukan miliknya (`order.id_user != auth()->id()`), server mengembalikan **HTTP 403 Forbidden**.

### 5.3. Batalkan Pesanan Belum Dibayar
* `POST /api/v1/orders/{id}/cancel`:
  * Hanya boleh dieksekusi jika `order_status == 'menunggu_pembayaran'`.
  * Melepaskan reservasi stok secara idempoten: `reserved_stock = GREATEST(0, reserved_stock - quantity)`.
  * Mengubah status order menjadi `'dibatalkan'` dan status pembayaran menjadi `'rejected'`.

---

## 6. Kelompok Endpoint: Pembayaran & Verifikasi (`/payments`)

### 6.1. Unggah Bukti Bayar (Customer)
* **Method & Path:** `POST /api/v1/payments/{id}/submit-proof`
* **Role Diizinkan:** `customer` (Hanya pemilik pesanan)
* **Aturan Bisnis:**
  * Memeriksa apakah `payments.expired_at` belum terlewati. Jika sudah expired, unggah bukti ditolak (**HTTP 422 Unprocessable Content**).
  * Status pembayaran beralih menjadi `'pending_verification'`.
  * Pesanan tetap berstatus `'menunggu_pembayaran'`.
  * Reservasi stok tetap terlindungi dan cron auto-expire tidak membatalkan pesanan ini selama dalam antrean peninjauan kasir.

---

### 6.2. Verifikasi Pembayaran (Admin Toko / Kasir)
* **Method & Path:** `POST /api/v1/admin/payments/{id}/verify`
* **Role Diizinkan:** `admin`, `super_admin` (**CUSTOMER DILARANG KERAS**)
* **Request Body:**
  ```json
  {
    "approve": true,
    "rejection_reason": null
  }
  ```
* **Alur Transaksi Finansial:**
  * Jika `approve == true`:
    1. Kunci baris order dan payment.
    2. Validasi status pembayaran saat ini belum `'paid'` (mencegah double confirmation).
    3. Ubah `payments.payment_status = 'paid'`, `payments.paid_at = NOW()`.
    4. Ubah `orders.order_status = 'diproses'`.
    5. Finalisasi stok varian: `stock -= quantity` dan `reserved_stock -= quantity`.
    6. Kirim notifikasi konfirmasi ke pembeli.
  * Jika `approve == false` atau pembayaran melewati batas waktu:
    1. Ubah `payments.payment_status = 'rejected'`.
    2. Lepaskan reservasi stok: `reserved_stock = GREATEST(0, reserved_stock - quantity)`.
    3. Ubah `orders.order_status = 'dibatalkan'`, simpan `cancel_reason`.

---

## 7. Kelompok Endpoint: Click & Collect Pickup Workflow (`/admin/pickups`)

* `POST /api/v1/admin/orders/{id}/ready`:
  * Staf toko telah selesai mengemas barang.
  * Menerbitkan `pickup_code` CSPRNG unik (format `TWL-XXXXXX`, 6 karakter acak non-ambigu).
  * Mengubah `orders.order_status = 'siap_diambil'` dan mencatat `orders.ready_at = NOW()`.
  * Mengirimkan notifikasi tiket pickup siap diambil ke customer.
* `POST /api/v1/admin/pickups/validate`:
  * Kasir memasukkan/memindai kode pickup dari pelanggan yang datang ke toko.
  * Memvalidasi keabsahan kode dan menampilkan rincian barang fisik yang harus diserahkan.
* `POST /api/v1/admin/pickups/confirm`:
  * Konfirmasi penyerahan barang fisik secara atomik.
  * Mengubah `orders.order_status = 'selesai'`, mencatat `handled_by_admin = auth()->id()`, dan `picked_up_at = NOW()`.

---

## 8. Kelompok Endpoint: Notifikasi (`/notifications`)

* `GET /api/v1/notifications`: Mengambil notifikasi terisolasi milik user yang sedang login beserta badge counter unread.
* `PATCH /api/v1/notifications/{id}/read`: Menandai satu notifikasi telah dibaca.
* `POST /api/v1/notifications/read-all`: Menandai seluruh notifikasi telah dibaca.

---

## 9. Kelompok Endpoint: Super Admin (`/super-admin`)

* `GET /api/v1/super-admin/dashboard`: Rekapitulasi finansial toko, grafik pesanan, dan pemantauan stok menipis.
* `GET /api/v1/super-admin/reports`: Laporan penjualan historis berdasarkan rentang tanggal.
* `GET /api/v1/super-admin/store-admins` & `POST /api/v1/super-admin/store-admins`: Manajemen akun kasir dan staf toko dengan relasi `created_by = auth()->id()`.
