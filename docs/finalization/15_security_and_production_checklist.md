# VELOURA - SECURITY MATRIX & PRODUCTION READINESS CHECKLIST

---

## 1. Matriks Akses REST API (77 Routes)

| Kategori Endpoint | Guest | Customer | Admin Toko | Super Admin | Midtrans Webhook |
| :--- | :---: | :---: | :---: | :---: | :---: |
| `GET /health`, `/store/info`, `/categories`, `/products`, `/media/products/{file}` | ALLOW | ALLOW | ALLOW | ALLOW | N/A |
| `POST /auth/register`, `/auth/login`, `/auth/firebase`, `/auth/forgot-password` | ALLOW (throttled) | ALLOW | ALLOW | ALLOW | N/A |
| `GET /auth/me`, `PUT /auth/profile`, `POST /auth/change-password`, `POST /auth/logout` | 401 | ALLOW | ALLOW | ALLOW | N/A |
| `/wishlist/*`, `/cart/*`, `/checkout/*`, `/orders`, `/orders/{id}/cancel`, `POST /orders/{id}/payment` | 401 | ALLOW (milik sendiri) | 403 | 403 | N/A |
| `GET /orders/{id}/payment`, `POST .../refresh`, `GET .../qr` | 401 | ALLOW (milik sendiri) | ALLOW | ALLOW | N/A |
| `/notifications/*` | 401 | ALLOW (milik sendiri) | ALLOW (milik sendiri) | ALLOW (milik sendiri) | N/A |
| `/admin/*` (dashboard, categories, products, uploads, adjust-stock, orders, ready-for-pickup, pickups/validate & complete) | 401 | 403 | ALLOW (bila `must_change_password=false`) | ALLOW | N/A |
| `/super-admin/*` (dashboard, audit-logs, admins CRUD/status/reset, reports/*, export CSV/PDF, `PUT /store-settings`) | 401 | 403 | 403 | ALLOW | N/A |
| `POST /payments/midtrans/notification` | Verified via SHA-512 `Signature Secret Key` + `GET /v2/{id}/status` | - | - | - | ALLOW (CSRF-exempt khusus) |

---

## 2. Daftar Blocker Wajib Sebelum Production (Status Saat Ini: NOT READY)

1. **Infrastruktur Production HTTPS**: Web server multi-worker (Nginx + PHP-FPM / FrankenPHP), TLS valid, `APP_DEBUG=false`, `APP_ENV=production`.
2. **Upgrade MariaDB**: Migrasi dari MariaDB 10.4.32 (EOL) ke MariaDB 11.4 LTS.
3. **Konfigurasi SMTP Nyata**: Mengisi kredensial SMTP terverifikasi di `.env` agar `Forgot Password` dan notifikasi email benar-benar terkirim.
4. **Firebase Token Revocation Check**: Saat ini verifikasi JWT menggunakan Google X.509 public keys (`GooglePublicKeyFirebaseVerifier`), yang memvalidasi signature/issuer/audience/expiration namun belum mengecek *revoked tokens* atau *disabled Firebase users* secara real-time. Untuk Production, tambahkan Firebase Admin SDK dengan service account key yang disimpan aman di secret manager server.
5. **Live Midtrans Webhook Staging/Production**: Mendaftarkan URL HTTPS webhook dan memverifikasi pengiriman notifikasi asli dari server Midtrans.
6. **Aktivasi Merchant Midtrans Production**: Setelah seluruh poin 1–5 lulus, baru mengaktifkan kredensial Production secara resmi (saat ini `force_sandbox_only` dan `MIDTRANS_IS_PRODUCTION=false` terkunci aman).
7. **Apache XAMPP `htdocs` Exposure**: Pastikan Apache XAMPP dimatikan saat demonstrasi lokal atau dikonfigurasi agar `backend/.env`, `.git`, dan `database/` tidak pernah dapat diakses via HTTP.
