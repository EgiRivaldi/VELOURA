# VELOURA - FINAL TESTING MATRIX (PHASE 8)

Tanggal: 9 Desember 2026  
Branch: `phase-8-finalization`

---

## 1. Automated Backend Test Suite (`db_veloura_test`)

| Test File | Cakupan Utama | Status |
| :--- | :--- | :--- |
| `AuthAndRoleAuthorizationTest` | Registrasi customer-only, login/me/logout Sanctum, RBAC 3 role, token expired, rate limit, akun nonaktif, portal scope, SPA session | **PASS** |
| `FirebaseAuthAndRecoveryTest` | Verifikasi RS256 Firebase Google, reject tampered/expired/wrong-project/unverified, account linking password check, blokir takeover Admin, forgot/reset password, CA bundle fail-closed, key rotation | **PASS** |
| `CatalogEndpointsTest` | Kategori aktif, katalog produk aktif, validasi pagination & sorting | **PASS** |
| `ProductInventoryManagementTest` | Seeder idempoten, CRUD produk/varian/kategori Admin, upload foto & reject file berbahaya, `stock_adjustments` + concurrency conflict, proteksi hapus produk berriwayat | **PASS** |
| `CustomerTransactionPhase4Test` | Wishlist persisten & isolasi, Cart CRUD tanpa reservasi stok, Checkout harga server-side, idempotency key, pembatalan & kedaluwarsa, visibilitas order Admin | **PASS** |
| `ConcurrentCheckoutRaceTest` | 2 koneksi database independen memperebutkan 1 stok terakhir (anti-oversell) | **PASS** |
| `MidtransPaymentGatewayPhase5Test` | Sandbox enforcement, blokir Production, QRIS charge idempotency, timeout & 404 grace, validasi nominal/fraud, atomic stock commit 1x, SHA-512 `Signature Secret Key` webhook, late settlement reconciliation, safe cancel/expire, QR proxy v2/v4 + SSRF + redirect + magic bytes, GMT+7 -> UTC timezone | **PASS** |
| `ClickCollectAndNotificationsPhase6Test` | Tandai Siap Diambil idempoten, penolakan unpaid/cancelled/expired/uncommitted, CSPRNG `VLR-XXXXXX`, isolasi kode Customer, validasi + `confirmation_token`, atomic completion anti-reuse, rate limit, tidak mengurangi stok 2x, notifikasi deduplikasi, isolasi, pagination & nullable fields | **PASS** |
| `SuperAdminAndReportsPhase7Test` | CRUD Admin Toko, paksa role `admin`, blokir privilege escalation, deaktivasi + pencabutan token & sesi, isolasi Sandbox vs Production, legacy unverified, WIB boundaries, produk terlaris, inventori read-only, CSV formula injection guard, PDF 1.4 export, Store Settings & Audit Log | **PASS** |
| `Phase8FinalSecurityHardeningTest` | Penegakan backend `must_change_password` (`403 password_change_required`), blokir reuse password lama, `POST /auth/change-password`, non-enumerating forgot password saat SMTP belum aktif | **PASS** |
| `DatabaseSchemaCompatibilityTest` & `HealthAndSecurityTest` | Isolasi DB test, skema 23 migrasi, health non-sensitif, CORS allowlist | **PASS** |

---

## 2. Automated Frontend & Build Checks

| Pemeriksaan | Status | Catatan |
| :--- | :--- | :--- |
| `flutter analyze --no-pub` | **PASS** | `No issues found!` |
| `flutter build web --release --no-pub` | **PASS** | Output `build/web/` bersih tanpa kebocoran secret |
| `flutter test --reporter expanded` (Agent shell) | **BLOCKED** | Proxy loopback Agent (`WebSocketException HTTP 403`). Jalankan manual di Windows PowerShell lokal: `flutter test --reporter expanded` |

---

## 3. Manual End-to-End Verification Matrix

| Alur | Status | Keterangan |
| :--- | :--- | :--- |
| Google Authentication (Popup nyata `veloura-13191`) | **PASS (Uji Pengguna Phase 2 Hotfix)** | Terverifikasi di Chrome lokal |
| Product & Inventory Management | **PASS (Uji Pengguna Phase 3)** | Terverifikasi di browser lokal |
| Wishlist, Cart, Checkout & Stock Reservation | **PASS (Uji Pengguna Phase 4)** | Terverifikasi di browser lokal |
| Midtrans Core API Sandbox QRIS + Simulator Settlement | **PASS (Uji Pengguna Phase 5 Hotfix)** | Invoice `VLR-20261209-000002` lunas & stok committed |
| Click & Collect, Pickup Code & Order Completion | **PASS (Uji Pengguna Phase 6)** | Terverifikasi di browser lokal |
| Customer Notifications (pasca-hotfix timeout) | **PASS (Uji Pengguna Phase 6 Hotfix)** | Checklist notifikasi selesai |
| Super Admin, Manajemen Admin, Laporan & Ekspor CSV/PDF | **PASS (Konfirmasi Pengguna Phase 7)** | Disarankan uji ulang skenario lengkap 28 langkah pada `16_demo_scenario.md` |
| Responsive Viewport Matrix (360px - 1920px) | **DEFERRED (Manual Pending)** | Memerlukan inspeksi visual manual di Chrome DevTools |
| Live Midtrans Webhook Delivery ke Staging HTTPS | **DEFERRED** | Memerlukan endpoint publik HTTPS |
| LAN Smartphone Testing via Wi-Fi | **DEFERRED (Manual Pending)** | Memerlukan setup jaringan lokal pengguna (lihat `13_deployment_readiness_guide.md`) |
