# VELOURA - PHASE 6 HOTFIX REPORT: CUSTOMER NOTIFICATION TIMEOUT

Tanggal: 9 Desember 2026  
Workspace: `C:\xampp\htdocs\VELOURA`  
Branch: `phase-6-click-collect-notifications`

---

## 1. Root Cause Berdasarkan Bukti Aktual

Audit langsung terhadap database `db_twinslady_dev`, `backend/storage/logs/laravel.log`, server lokal `http://localhost:8000`, serta source code Flutter (`customer_shell.dart`, `customer_notifications_page.dart`, `notification_provider.dart`, `api_client.dart`) menemukan akar masalah berikut:

1. **Bukan error database / N+1 / slow query di Laravel**:
   - Tabel `notifications` di `db_twinslady_dev` memiliki indeks lengkap (`PRIMARY`, `uk_notifications_event`, `id_user`, `idx_notifications_user_read`) dan berisi 1 baris nyata (`#1 user=10 type=order_ready order=2 read=0`).
   - Tidak ada error pada `laravel.log` untuk `/api/v1/notifications`.
   - Benchmark internal controller: `NotificationController::index()` selesai dalam **~64 ms** dan `unreadCount()` dalam **~1.3 ms**.
2. **Eager Mount Request Storm pada `CustomerShell` + Server Single-Threaded `php artisan serve`**:
   - Pengukuran langsung ke `http://localhost:8000` (PHP built-in development server single-threaded pada Windows) menunjukkan latensi satu request HTTP tunggal sekitar **250–614 ms** (`health`: `613.8 ms`, `notifications`: `341.99 ms`, `unread-count`: `251.83 ms`).
   - Sebelumnya, `CustomerShell` menggunakan `IndexedStack` yang **langsung me-mount seluruh 5 tab sekaligus saat login/load awal**, sehingga menembakkan **7+ request API bersamaan** (`categories`, `products`, `wishlist`, `cart`, `orders`, `notifications?per_page=50`, `notifications/unread-count`, ditambah request gambar produk `/api/v1/media/products/...`) ke server PHP single-threaded.
   - Akibat antrean serial pada `php artisan serve` + Sanctum session lock, `GET /api/v1/notifications?per_page=50` melewati batas timeout 15 detik (`TimeoutException`), sementara `GET /api/v1/notifications/unread-count` sempat selesai dan menampilkan badge angka **`1`**.
3. **Permanent Cached Error Trap pada `CustomerNotificationsPage`**:
   - Riverpod `FutureProvider` (`userNotificationsProvider`) menyimpan status `AsyncError(TimeoutException)` secara permanen setelah gagal pada mount awal.
   - Saat Customer kemudian membuka tab **Notifikasi** (Tab 3), `CustomerShell` tidak menyegarkan `userNotificationsProvider`.
   - Widget `error:` pada `CustomerNotificationsPage` (serta `AdminNotificationsPage` & `SANotificationsPage`) merender `Center(child: Text(...))` **tanpa tombol "Coba Lagi"** dan **bukan widget scrollable (`ListView`)**, sehingga `RefreshIndicator` (pull-to-refresh) tidak bisa ditarik sama sekali untuk keluar dari error state.

---

## 2. Status HTTP & Durasi Request Sebelum Perbaikan

- **Internal Laravel Kernel**:
  - `NotificationController::index()` -> HTTP `200`, durasi `64.04 ms`
  - `NotificationController::unreadCount()` -> HTTP `200`, durasi `1.33 ms`
- **Live `http://localhost:8000` (single request probe)**:
  - `GET /api/v1/health` -> HTTP `200`, `613.8 ms`
  - `GET /api/v1/notifications` (unauthenticated probe) -> HTTP `401`, `341.99 ms`
  - `GET /api/v1/notifications/unread-count` (unauthenticated probe) -> HTTP `401`, `251.83 ms`
- **Browser saat startup burst (5 tab eager-mounted sekaligus)**: `GET /api/v1/notifications?per_page=50` mengalami `TimeoutException` (> 15 detik) dan terjebak pada cache error Riverpod.

---

## 3. Daftar File yang Diubah

- `backend/app/Http/Controllers/Api/V1/NotificationController.php`
- `backend/app/Http/Resources/Api/V1/NotificationResource.php`
- `backend/tests/Feature/ClickCollectAndNotificationsPhase6Test.php`
- `lib/features/customer/customer_shell.dart`
- `lib/features/customer/customer_notifications_page.dart`
- `lib/features/admin/admin_notifications_page.dart`
- `lib/features/super_admin/sa_notifications_page.dart`
- `docs/finalization/08b_notification_timeout_hotfix_report.md`

---

## 4. Perbaikan Backend

1. **`NotificationController::index()`**: Menambahkan `select([...])` eksplisit pada kolom yang dibutuhkan, menjaga pagination aman (`per_page` max 50, urutan `orderByDesc('id_notification')`), dan ownership check ketat (`where('id_user', $user->id_user)`).
2. **`NotificationResource`**: Memastikan seluruh field historis nullable (`type`, `related_order_id`, `title`, `message`, `is_read`, `read_at`, `created_at`) diserialisasi aman tanpa risiko error null atau circular reference.

---

## 5. Perbaikan Flutter

1. **Lazy Tab Mounting pada `CustomerShell` (`lib/features/customer/customer_shell.dart`)**:
   - Mengubah `CustomerShell` menjadi `ConsumerStatefulWidget` dengan `_visitedTabs = {0}`. Tab 1–4 (`Kategori`, `Pesanan`, `Notifikasi`, `Profil`) hanya di-mount saat pengguna benar-benar membukanya (menghilangkan startup request storm pada `php artisan serve`, sambil tetap mempertahankan state tab yang sudah dibuka dan badge unread count pada Floating Bottom Navigation Bar).
   - Saat berpindah ke tab **Notifikasi** (Tab 3), `userNotificationsProvider` dan `unreadNotificationsCountProvider` disegarkan secara terkontrol (1x per perpindahan tab, tanpa loop).
2. **Error State Recovery & Pull-to-Refresh (`CustomerNotificationsPage`, `AdminNotificationsPage`, `SANotificationsPage`)**:
   - Membungkus state `error:` dan `EmptyState` dalam `ListView(physics: const AlwaysScrollableScrollPhysics())` sehingga pull-to-refresh selalu berfungsi.
   - Menambahkan tombol **"Coba Lagi"** pada error state untuk menyegarkan daftar notifikasi & badge.
   - Menambahkan `await ref.read(...future)` pada `RefreshIndicator.onRefresh` serta penanganan error SnackBar pada aksi `markAllAsRead`.
   - Tidak ada perubahan pada tema pink-putih, Poppins, maupun Floating Bottom Navigation Bar, dan tidak ada fallback ke mock notification.

---

## 6. Status HTTP & Durasi Request Setelah Perbaikan

- Benchmark `NotificationController::index()` -> HTTP `200`, **`34.82 ms`** (0 N+1 queries, explicit column select).
- Benchmark `NotificationController::unreadCount()` -> HTTP `200`, **`3.6 ms`**.
- Saat login/buka Customer Beranda, `GET /api/v1/notifications?per_page=50` tidak lagi menumpuk bersamaan dengan seluruh tab lain pada startup, dan baru dipanggil ketika Customer membuka tab **Notifikasi** (atau pull-to-refresh / klik **Coba Lagi**).

---

## 7. Hasil Regression Tests

| Pemeriksaan | Status | Hasil Aktual |
| :--- | :--- | :--- |
| `php artisan test` (isolated `db_veloura_test`) | **PASS** | **74 passed (733 assertions)**, 0 failed (`11.06s`) |
| `composer audit` | **PASS** | `No security vulnerability advisories found.` |
| `flutter analyze --no-pub` | **PASS** | `No issues found! (15.1s)` |
| `flutter test --reporter expanded` (Agent shell) | **BLOCKED** | Proxy loopback Agent (`WebSocketException HTTP 403`), jalankan lokal di PowerShell |
| Verifikasi Browser Nyata (`Notifikasi Saya`) | **DEFERRED (Menunggu Uji Pengguna)** | Menunggu reload Flutter Web & pengujian langsung di browser Anda |

---

## 8. Panduan Pengujian Browser Pengguna

1. **Refresh / Hot Restart** aplikasi Flutter Web pada `http://localhost:8080`.
2. Login sebagai **Customer** (yang memiliki pesanan `VLR-20261209-000002`).
3. Periksa badge pada ikon **Notifikasi** di Floating Bottom Navigation Bar.
4. Klik tab **Notifikasi**:
   - Pastikan daftar notifikasi termuat cepat tanpa timeout (mis. "Pesanan Siap Diambil di Toko" / "Pesanan Selesai Diambil").
   - Klik salah satu notifikasi -> pastikan menandai sudah dibaca, badge berkurang, dan membuka halaman **Detail Pesanan** terkait.
   - Uji ikon **"Tandai Semua Dibaca"** di pojok kanan atas -> pastikan badge menjadi 0.
   - Uji pull-to-refresh -> pastikan loading selesai bersih.
5. Logout dan login dengan akun lain -> pastikan notifikasi tidak tercampur antar-akun.
6. Jalankan `flutter test --reporter expanded` di Windows PowerShell lokal.

---

## 9. Kendala yang Masih Tersisa

- `php artisan serve` pada Windows secara alami bersifat single-threaded; dengan lazy tab mounting di `CustomerShell`, request tidak lagi bertumpuk saat login, namun untuk lingkungan Production tetap wajib menggunakan web server multi-worker (mis. Nginx + PHP-FPM / FrankenPHP / Apache).
- `flutter test` di terminal Agent tetap `BLOCKED` oleh proxy loopback `HTTP 403`.
