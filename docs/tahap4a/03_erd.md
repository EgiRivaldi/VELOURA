# ENTITY RELATIONSHIP DIAGRAM (ERD) - VELOURA
## Proyek: VELOURA (sebelumnya Twinslady Kedaton) - E-Commerce Fashion Click & Collect
**Tanggal Revisi:** 11 November 2026  
**Format Diagram:** Mermaid ER Diagram (GitHub Flavored Markdown Compatible)  
**Status Basis Data:** Terverifikasi Fisik (MariaDB 10.4.32 / InnoDB Engine)

---

## 1. ERD Existing (Terverifikasi Fisik 9 Tabel)

Diagram di bawah ini menggambarkan struktur 9 tabel yang **benar-benar terverifikasi ada** di database fisik MariaDB `db_twinslady`:

```mermaid
erDiagram
    users ||--o{ orders : "places"
    users ||--o{ carts : "owns"
    users ||--o{ notifications : "receives"
    users ||--o{ users : "creates (store_admin)"
    users ||--o{ orders : "handles (store_admin)"
    
    categories ||--o{ products : "contains"
    
    products ||--o{ carts : "added_to"
    products ||--o{ order_items : "purchased_in"
    
    orders ||--|{ order_items : "comprises"
    orders ||--o| payments : "paid_through"
    
    payment_methods ||--o{ payments : "utilized_by"

    users {
        int id_user PK
        string auth_provider
        string provider_uid UK
        string username UK
        string email UK
        string phone_number UK
        string password
        string full_name
        string role
        string profile_photo
        string instagram_url
        string tiktok_url
        string facebook_url
        string bio
        int created_by FK
        datetime created_at
    }

    categories {
        int id_category PK
        string category_name
        string icon_url
        string description
    }

    products {
        int id_product PK
        int id_category FK
        string product_name
        int price
        int stock
        string sizes
        string colors
        string description
        string image_url
        boolean is_available
        datetime updated_at
    }

    carts {
        int id_cart PK
        int id_user FK
        int id_product FK
        string selected_size
        string selected_color
        int quantity
        datetime added_at
    }

    orders {
        int id_order PK
        string invoice_number UK
        int id_user FK
        int subtotal_price
        int admin_fee
        int grand_total
        string pickup_code UK
        string order_status
        int handled_by_admin FK
        datetime order_date
        datetime picked_up_at
    }

    order_items {
        int id_order_item PK
        int id_order FK
        int id_product FK
        string selected_size
        string selected_color
        int quantity
        int price_at_purchase
    }

    payment_methods {
        int id_payment_method PK
        string method_name
        string method_type
        string bank_code
        int admin_fee
        string logo_url
        boolean is_active
    }

    payments {
        int id_payment PK
        int id_order FK
        int id_payment_method FK
        string payment_code
        string proof_image_url
        int amount_to_pay
        string payment_status
        datetime paid_at
        datetime expired_at
    }

    notifications {
        int id_notification PK
        int id_user FK
        string title
        string message
        boolean is_read
        datetime created_at
    }
```

---

## 2. ERD Proposed (Rancangan Skema Final 10 Tabel)

Diagram di bawah ini menyajikan penyempurnaan skema relasional dengan tabel `product_variants` sebagai Single Source of Truth stok fisik dan reservasi, relasi 1 : N ke `order_items`, serta atribut operasional Click & Collect:

```mermaid
erDiagram
    users ||--o{ orders : "places"
    users ||--o{ carts : "owns"
    users ||--o{ notifications : "receives"
    users ||--o{ users : "creates (store_admin)"
    users ||--o{ orders : "handles (store_admin)"
    
    categories ||--o{ products : "categorizes"
    
    products ||--|{ product_variants : "has_variants"
    products ||--o{ order_items : "referenced_in"
    
    product_variants ||--o{ carts : "held_in"
    product_variants ||--o{ order_items : "reserved_in (1 to N)"
    
    orders ||--|{ order_items : "contains"
    orders ||--o| payments : "settled_via"
    orders ||--o{ notifications : "triggers"
    
    payment_methods ||--o{ payments : "defines_channel"

    users {
        int id_user PK
        string auth_provider
        string provider_uid UK
        string username UK
        string email UK
        string phone_number UK
        string password
        string full_name
        string role
        string profile_photo
        int created_by FK
        datetime created_at
    }

    categories {
        int id_category PK
        string category_name
        string icon_url
        string description
    }

    products {
        int id_product PK
        int id_category FK
        string product_name
        int price
        int stock "Aggregate Cache"
        string sizes "Archive"
        string colors "Archive"
        string description
        string image_url
        boolean is_available
        datetime updated_at
    }

    product_variants {
        int id_variant PK
        int id_product FK
        string sku UK
        string size
        string color
        int stock "Physical Inventory SSoT"
        int reserved_stock "Active Reservation SSoT"
        boolean is_active
        datetime created_at
        datetime updated_at
    }

    carts {
        int id_cart PK
        int id_user FK
        int id_product FK
        int id_variant FK
        string selected_size
        string selected_color
        int quantity
        datetime added_at
    }

    orders {
        int id_order PK
        string invoice_number UK
        int id_user FK
        int subtotal_price
        int admin_fee
        int grand_total
        string pickup_code UK
        string order_status
        int handled_by_admin FK
        string notes
        string cancel_reason
        datetime order_date
        datetime ready_at
        datetime picked_up_at
    }

    order_items {
        int id_order_item PK
        int id_order FK
        int id_product FK
        int id_variant FK
        string selected_size "Historical Snapshot"
        string selected_color "Historical Snapshot"
        int quantity
        int price_at_purchase "Historical Snapshot"
    }

    payment_methods {
        int id_payment_method PK
        string method_name
        string method_type
        string bank_code
        int admin_fee
        string logo_url
        boolean is_active
    }

    payments {
        int id_payment PK
        int id_order FK
        int id_payment_method FK
        string payment_code
        string proof_image_url
        int amount_to_pay
        string payment_status
        string gateway_ref
        string idempotency_key UK
        datetime paid_at
        datetime expired_at "Payment Window SSoT"
    }

    notifications {
        int id_notification PK
        int id_user FK
        string type
        int related_order_id FK
        string event_key UK
        string title
        string message
        boolean is_read
        datetime created_at
    }
```

---

## 3. Penjelasan Kardinalitas Relasi Kunci

1. **`product_variants` ke `order_items` (1 : N)**
   * Satu baris spesifikasi varian fisik dapat dipesan oleh **banyak pesanan pelanggan (`order_items`)** yang berbeda.
   * Total nilai `product_variants.reserved_stock` adalah jumlah agregat kuantitas dari seluruh baris `order_items` yang terhubung ke pesanan dengan status `'menunggu_pembayaran'`.
2. **`orders` ke `payments` (1 : 1, Mandatori saat Checkout)**
   * Satu pesanan Click & Collect memiliki 1 catatan pembayaran yang memuat batas waktu kedaluwarsa bayar (`payments.expired_at`).
3. **`products` ke `product_variants` (1 : N, Komposisi)**
   * Satu produk wajib memiliki setidaknya 1 varian aktif sebagai penampung stok fisik.
