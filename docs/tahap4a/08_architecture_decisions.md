# ARCHITECTURAL DECISION RECORDS (ADR) — REVISI FINAL
## Proyek: VELOURA (sebelumnya Twinslady Kedaton) - E-Commerce Fashion Click & Collect
**Tanggal Revisi:** 11 November 2026  
**Status:** Diterima & Diselaraskan dengan MariaDB 10.4.32

---

## ADR-01: Single Source of Truth Persediaan Stok via `product_variants.stock`

### Konteks
Aplikasi menjual produk fesyen wanita (Tas, Sepatu, Sandal, Dompet) dengan spesifikasi ukuran dan warna. Pada tabel `products`, kolom `sizes` dan `colors` memuat string berpemisah koma dan kolom `stock` mencatat nilai agregat, sehingga terjadi pelanggaran 1NF dan ketidakmampuan melacak persediaan per varian fisik.

### Keputusan
1. Menetapkan `product_variants.stock` sebagai **Satu-satunya Sumber Kebenaran (Single Source of Truth)** persediaan barang fisik di toko.
2. Kolom `products.stock` dipertahankan sementara sebagai **Read-Only Summary Cache** untuk keperluan presentasi katalog dan backward-compatibility dengan UI Flutter.
3. Sinkronisasi dilakukan otomatis via Laravel Model Observer (`ProductVariantObserver`) atau MySQL Trigger. Dilarang melakukan update langsung pada `products.stock`.

---

## ADR-02: Concurrency Control & Row-Level Locking (`SELECT ... FOR UPDATE`)

### Konteks
Toko fisik memiliki stok terbatas. Jika beberapa pelanggan melakukan checkout secara bersamaan untuk varian barang yang tersisa sedikit, terdapat risiko *race condition* dan *overselling*.

### Keputusan
1. Menggunakan transaksi database ACID dengan storage engine **InnoDB**.
2. Mengunci baris varian dengan *pessimistic row-level locking* (`SELECT ... FOR UPDATE`) terurut (`ORDER BY id_variant ASC`) saat checkout.

---

## ADR-03: Multi-Order Reservation (1 : N) & Built-in Counter `reserved_stock`

### Konteks
Perlu diputuskan bagaimana kuantitas reservasi pesanan unpaid dihitung, dilepaskan, dan direkonsiliasi.

### Keputusan
1. **Relasi 1 : N:** Ditegaskan bahwa satu varian produk (`product_variants`) dapat direservasi oleh **BANYAK pesanan pelanggan (`order_items`)** secara bersamaan.
2. Nilai `product_variants.reserved_stock` adalah agregat kuantitas dari seluruh pesanan berstatus `'menunggu_pembayaran'`.
3. **Pelepasan Idempoten:** Pelepasan reservasi saat pembatalan atau kedaluwarsa dilindungi guard:
   `UPDATE product_variants SET reserved_stock = GREATEST(0, reserved_stock - quantity)`.
4. **Self-Healing Reconciliation:** Disediakan query rekonsiliasi harian oleh scheduler untuk memulihkan potensi anomali *orphan reservation*.

---

## ADR-04: Keamanan CSPRNG Pickup Code dan Proteksi BOLA (URL Tampering)

### Konteks
Kode pickup adalah bukti pengambilan fisik di toko. Parameter ID pesanan rentan terhadap eksploitasi *Broken Object Level Authorization* (BOLA).

### Keputusan
1. Kode pickup digenerate menggunakan CSPRNG (`TWL-[23456789ABCDEFGHJKLMNPQRSTUVWXYZ]{6}`, 32 karakter non-ambigu) hanya saat barang berstatus `'siap_diambil'`.
2. Validasi dan serah terima kode pickup di kasir **hanya boleh dieksekusi oleh role `admin` atau `super_admin`**.
3. Akses detail pesanan dilindungi *ownership check* di API: jika customer mencoba mengakses pesanan milik akun lain, server melempar **HTTP 403 Forbidden**.

---

## ADR-05: Batas Kedaluwarsa Terpusat pada `payments.expired_at` (Tanpa `orders.expired_at`)

### Konteks
Tabel fisik `payments` sudah memiliki kolom `expired_at DATETIME NOT NULL`. Perlu diputuskan apakah `orders.expired_at` harus ditambahkan.

### Keputusan
1. **Tidak menambahkan `orders.expired_at`**. Batas waktu pembayaran (aturan 24 jam) dipusatkan secara eksklusif pada `payments.expired_at`.
2. Menghindari redundansi data dan risiko perbedaan waktu (*timestamp divergence*) antara tabel order dan payment.
3. Cron auto-expire cukup mengecek `payments.payment_status = 'unpaid'` dan `payments.expired_at < NOW()`.

---

## ADR-06: Kebijakan Pending Verification, Late Payment, & Idempotensi Checkout

### Konteks
Kondisi khusus pada pembayaran transfer bank / QRIS: unggah bukti bayar yang sedang ditinjau kasir, pembayaran yang melewati batas waktu, dan klik ganda saat checkout.

### Keputusan
1. **Pending Verification Policy:** Status pembayaran menjadi `'pending_verification'`. Pesanan tetap `'menunggu_pembayaran'` dan kebal dari auto-expire selama dalam antrean peninjauan kasir (grace period 12 jam).
2. **Late Payment Handling:** Pembayaran yang melewati batas waktu ditolak otomatis (`'expired'`). Kasir tidak dapat memproses pesanan tersebut tanpa pengecekan stok ulang atau prosedur refund.
3. **Checkout Idempotency:** Header `X-Idempotency-Key` (UUID) disimpan di `payments.idempotency_key` untuk mencegah pembuatan order dan reservasi ganda saat koneksi tidak stabil.
