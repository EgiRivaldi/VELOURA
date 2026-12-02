# PEMETAAN MODEL FLUTTER DART DENGAN SKEMA MYSQL / MARIADB
## Proyek: VELOURA (sebelumnya Twinslady Kedaton) - E-Commerce Fashion Click & Collect
**Tanggal Revisi:** 11 November 2026  
**Status:** Terverifikasi Fisik (MariaDB 10.4.32 / InnoDB)

---

## 1. Strategi Konversi dan Adaptasi Lapisan Data

### 1.1. Konversi Primary Key (ID)
* **Basis Data MariaDB:** Bertipe `int(11)` auto increment (`1`, `2`, `3`).
* **Model Flutter Dart:** Bertipe `String` (`'usr_cust_01'`, `'prd_tas_01'`).
* **Implementasi Adaptor:**
  Setiap factory `fromMap()` pada model Flutter menggunakan `.toString()`:
  ```dart
  idProduct: map['id_product']?.toString() ?? '',
  idOrder: map['id_order']?.toString() ?? '',
  ```
  Hal ini menjamin kelancaran transisi ketika REST API mengirimkan ID dalam bentuk numerik tanpa memicu error tipe data di Flutter.

### 1.2. Penanganan Waktu Kedaluwarsa Transaksi (`expired_at`)
* Di tabel fisik `payments`, kolom `expired_at` sudah ada bertipe `DATETIME NOT NULL`.
* Di model Dart `PaymentModel`, atribut `final DateTime expiredAt` memetakan langsung kolom tersebut:
  ```dart
  expiredAt: DateTime.parse(map['expired_at']),
  ```
* **Koreksi Arsitektur:** Tidak perlu menambahkan `orders.expired_at` di tabel pesanan. Sesuai arsitektur *separation of concerns*, masa berlaku pembayaran diatur secara terpusat oleh entitas pembayaran (`payments.expired_at`), sedangkan pesanan cukup merujuk ke status pembayaran tersebut.

---

## 2. Tabel Pemetaan Model Dart vs Skema Fisik Database

### 2.1. Model `UserModel` vs Tabel `users`
File Dart: `lib/data/models/user_model.dart`

| Nama Kolom Fisik | Tipe MySQL | Atribut Dart | Tipe Dart | Nullable | Status Kecocokan | Rekomendasi Adaptor |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| `id_user` | INT(11) AI | `id` | `String` | NO | Beda Tipe/Nama | `map['id_user'].toString()`. |
| `full_name` | VARCHAR(100) | `name` | `String` | NO | Beda Nama | Map `full_name` $\rightarrow$ `name`. |
| `email` | VARCHAR(100) | `email` | `String` | YES | **COCOK** | Mapping langsung. |
| `role` | VARCHAR(20) | `role` | `String` | NO | **COCOK** | Nilai string `'customer'`, `'admin'`, `'super_admin'`. |
| `phone_number` | VARCHAR(20) | `phone` | `String?` | YES | Beda Nama | Map `phone_number` $\rightarrow$ `phone`. |
| `profile_photo` | TEXT | `avatarUrl` | `String?` | YES | Beda Nama | Map `profile_photo` $\rightarrow$ `avatarUrl`. |

---

### 2.2. Model `ProductModel` vs Tabel `products` & `product_variants`
File Dart: `lib/data/models/product_model.dart`

| Nama Kolom Fisik | Tipe MySQL | Atribut Dart | Tipe Dart | Nullable | Status Kecocokan | Rekomendasi Adaptor |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| `id_product` | INT(11) AI | `idProduct` | `String` | NO | Beda Tipe | `map['id_product'].toString()`. |
| `id_category` | INT(11) | `idCategory` | `String` | NO | Beda Tipe | `map['id_category'].toString()`. |
| `product_name` | VARCHAR(150) | `productName` | `String` | NO | **COCOK** | Mapping langsung. |
| `price` | INT(11) | `price` | `int` | NO | **COCOK** | Mapping langsung integer Rupiah. |
| `stock` | INT(11) | `stock` | `int` | NO | **COCOK** | Cache agregat total varian. |
| `sizes` | VARCHAR(100) | `sizes` | `String` | NO | **COCOK** | String arsip backward-compat. |
| `colors` | VARCHAR(100) | `colors` | `String` | NO | **COCOK** | String arsip backward-compat. |
| `description` | TEXT | `description` | `String` | YES | **COCOK** | Default `''` jika null. |
| `image_url` | TEXT | `imageUrl` | `String` | YES | **COCOK** | Path URL foto utama. |
| `is_available` | TINYINT(1) | `isAvailable` | `bool` | NO | Beda Tipe | `map['is_available'] == 1`. |
| `updated_at` | DATETIME | `updatedAt` | `DateTime` | YES | Beda Tipe | `DateTime.parse(map['updated_at'])`. |
| *(Relasi Varian)* | `product_variants` | *(Daftar Varian)*| `List<Variant>` | YES | Fitur Baru | Eager loading varian di API. |

---

### 2.3. Model `OrderModel` & `OrderItemModel` vs Tabel `orders` & `order_items`
File Dart: `lib/data/models/order_model.dart`

| Nama Kolom Fisik | Tipe MySQL | Atribut Dart | Tipe Dart | Nullable | Status Kecocokan | Rekomendasi Adaptor |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| `id_order` | INT(11) AI | `idOrder` | `String` | NO | Beda Tipe | `map['id_order'].toString()`. |
| `invoice_number` | VARCHAR(50) | `invoiceNumber` | `String` | NO | **COCOK** | Nomor invoice resmi. |
| `id_user` | INT(11) | `idUser` | `String` | NO | Beda Tipe | `map['id_user'].toString()`. |
| `subtotal_price` | INT(11) | `subtotalPrice` | `int` | NO | **COCOK** | Subtotal belanja. |
| `admin_fee` | INT(11) | `adminFee` | `int` | NO | **COCOK** | Biaya admin. |
| `grand_total` | INT(11) | `grandTotal` | `int` | NO | **COCOK** | Total tagihan. |
| `pickup_code` | VARCHAR(15) | `pickupCode` | `String?` | YES | **COCOK** | Kode CSPRNG (null jika belum siap). |
| `order_status` | VARCHAR(30) | `orderStatus` | `OrderStatus` | NO | Enum Mapping | Konversi via `OrderStatusExtension`. |
| `handled_by_admin` | INT(11) | `handledByAdmin` | `String?` | YES | Beda Tipe | `map['handled_by_admin']?.toString()`. |
| `order_date` | DATETIME | `orderDate` | `DateTime` | YES | Beda Tipe | `DateTime.parse(map['order_date'])`. |
| `ready_at` | DATETIME *(Baru)*| `readyAt` | `DateTime?` | YES | **COCOK** | Tanggal barang siap dikemas. |
| `picked_up_at` | DATETIME | `pickedUpAt` | `DateTime?` | YES | Beda Tipe | `map['picked_up_at'] != null ? DateTime.parse(...) : null`. |
| `notes` | VARCHAR(255) *(Baru)*| `notes` | `String` | YES | **COCOK** | Catatan pembeli. |
| `cancel_reason` | VARCHAR(255) *(Baru)*| *(Baru)* | `String?` | YES | Kolom Baru | Disimpan saat pembatalan order. |

---

### 2.4. Model `PaymentModel` vs Tabel `payments`
File Dart: `lib/data/models/payment_model.dart`

| Nama Kolom Fisik | Tipe MySQL | Atribut Dart | Tipe Dart | Nullable | Status Kecocokan | Rekomendasi Adaptor |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| `id_payment` | INT(11) AI | `idPayment` | `String` | NO | Beda Tipe | `map['id_payment'].toString()`. |
| `id_order` | INT(11) | `idOrder` | `String` | NO | Beda Tipe | `map['id_order'].toString()`. |
| `id_payment_method`| INT(11) | `idPaymentMethod`| `String` | NO | Beda Tipe | `map['id_payment_method'].toString()`. |
| `payment_code` | VARCHAR(255) | `paymentCode` | `String` | NO | **COCOK** | Kode bayar simulasi / VA. |
| `proof_image_url` | TEXT | `proofImageUrl`| `String?` | YES | **COCOK** | URL bukti transfer. |
| `amount_to_pay` | INT(11) | `amountToPay` | `int` | NO | **COCOK** | Nominal tagihan. |
| `payment_status` | VARCHAR(30) | `paymentStatus` | `String` | NO | **COCOK** | Status verifikasi dana. |
| `paid_at` | DATETIME | `paidAt` | `DateTime?` | YES | Beda Tipe | `DateTime.parse()`. |
| `expired_at` | DATETIME | `expiredAt` | `DateTime` | NO | **COCOK (Fisik Ada)**| `DateTime.parse(map['expired_at'])`. |
| `idempotency_key` | VARCHAR(64) *(Baru)*| - | - | YES | Fitur Backend | Disimpan di server untuk deduplikasi. |

---

### 2.5. Model `NotificationModel` vs Tabel `notifications`
File Dart: `lib/data/models/notification_model.dart`

| Nama Kolom Fisik | Tipe MySQL | Atribut Dart | Tipe Dart | Nullable | Status Kecocokan | Rekomendasi Adaptor |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| `id_notification` | INT(11) AI | `idNotification` | `String` | NO | Beda Tipe | `map['id_notification'].toString()`. |
| `id_user` | INT(11) | `idUser` | `String` | NO | Beda Tipe | `map['id_user'].toString()`. |
| `type` | VARCHAR(50) *(Baru)*| `type` | `String?` | NO | **COCOK** | Jenis notifikasi untuk deep linking. |
| `related_order_id`| INT(11) *(Baru)* | `relatedOrderId` | `String?` | YES | Beda Tipe | `map['related_order_id']?.toString()`. |
| `title` | VARCHAR(100) | `title` | `String` | NO | **COCOK** | Judul pesan. |
| `message` | TEXT | `message` | `String` | NO | **COCOK** | Isi pesan. |
| `is_read` | TINYINT(1) | `isRead` | `bool` | NO | Beda Tipe | `map['is_read'] == 1`. |
| `created_at` | DATETIME | `createdAt` | `DateTime` | YES | Beda Tipe | `DateTime.parse()`. |
