<?php

use App\Http\Controllers\Api\V1\AdminCategoryController;
use App\Http\Controllers\Api\V1\AdminDashboardController;
use App\Http\Controllers\Api\V1\AdminOrderController;
use App\Http\Controllers\Api\V1\AdminPickupController;
use App\Http\Controllers\Api\V1\AdminProductController;
use App\Http\Controllers\Api\V1\AuthController;
use App\Http\Controllers\Api\V1\CartController;
use App\Http\Controllers\Api\V1\CategoryController;
use App\Http\Controllers\Api\V1\CheckoutController;
use App\Http\Controllers\Api\V1\HealthController;
use App\Http\Controllers\Api\V1\MidtransWebhookController;
use App\Http\Controllers\Api\V1\NotificationController;
use App\Http\Controllers\Api\V1\OrderController;
use App\Http\Controllers\Api\V1\PaymentController;
use App\Http\Controllers\Api\V1\ProductController;
use App\Http\Controllers\Api\V1\ProductMediaController;
use App\Http\Controllers\Api\V1\StoreAdminManagementController;
use App\Http\Controllers\Api\V1\StoreSettingsController;
use App\Http\Controllers\Api\V1\SuperAdminDashboardController;
use App\Http\Controllers\Api\V1\SuperAdminReportController;
use App\Http\Controllers\Api\V1\WishlistController;
use Illuminate\Support\Facades\Route;

/*
|--------------------------------------------------------------------------
| API Routes — VELOURA Backend REST API (v1)
|--------------------------------------------------------------------------
*/

Route::prefix('v1')->group(function () {
    // ----------------------------------------------------------------------
    // 0. HEALTH CHECK (PUBLIC, NON-SENSITIVE)
    // ----------------------------------------------------------------------
    Route::get('/health', [HealthController::class, 'show']);
    Route::get('/store/info', [StoreSettingsController::class, 'publicInfo']);

    // ----------------------------------------------------------------------
    // 1. AUTENTIKASI (PUBLIC RATE-LIMITED & PROTECTED)
    // ----------------------------------------------------------------------
    Route::middleware('throttle:auth')->group(function () {
        Route::post('/auth/register', [AuthController::class, 'register']);
        Route::post('/auth/login', [AuthController::class, 'login']);
        Route::post('/auth/firebase', [AuthController::class, 'firebaseLogin']);
        Route::post('/auth/firebase/link', [AuthController::class, 'linkFirebaseAccount']);
        Route::post('/auth/forgot-password', [AuthController::class, 'forgotPassword']);
        Route::post('/auth/reset-password', [AuthController::class, 'resetPassword']);
    });

    Route::middleware(['auth:sanctum', 'active'])->group(function () {
        Route::get('/auth/me', [AuthController::class, 'me']);
        Route::put('/auth/profile', [AuthController::class, 'updateProfile']);
        Route::post('/auth/change-password', [AuthController::class, 'changePassword'])
            ->middleware('throttle:10,1');
    });

    Route::middleware('auth:sanctum')->group(function () {
        Route::post('/auth/logout', [AuthController::class, 'logout']);
    });

    // ----------------------------------------------------------------------
    // 2. KATALOG PRODUK, KATEGORI & MEDIA (PUBLIC READ-ONLY)
    // ----------------------------------------------------------------------
    Route::get('/categories', [CategoryController::class, 'index']);
    Route::get('/categories/{id}', [CategoryController::class, 'show']);
    Route::get('/products', [ProductController::class, 'index']);
    Route::get('/products/{id}', [ProductController::class, 'show']);
    Route::get('/media/products/{filename}', [ProductMediaController::class, 'show']);

    // ----------------------------------------------------------------------
    // 3. TRANSAKSI CUSTOMER (WISHLIST, KERANJANG, CHECKOUT, PESANAN)
    // ----------------------------------------------------------------------
    Route::middleware(['auth:sanctum', 'active', 'role:customer'])->group(function () {
        // Wishlist
        Route::get('/wishlist', [WishlistController::class, 'index']);
        Route::post('/wishlist', [WishlistController::class, 'store']);
        Route::delete('/wishlist/{productId}', [WishlistController::class, 'destroy']);

        // Keranjang Belanja
        Route::get('/cart', [CartController::class, 'index']);
        Route::post('/cart/items', [CartController::class, 'store']);
        Route::patch('/cart/items/{id}', [CartController::class, 'update']);
        Route::delete('/cart/items/{id}', [CartController::class, 'destroy']);
        Route::delete('/cart', [CartController::class, 'clear']);

        // Checkout & Reservasi Stok (Phase 4: tanpa payment gateway eksternal)
        Route::post('/checkout/preview', [CheckoutController::class, 'preview']);
        Route::post('/checkout', [CheckoutController::class, 'store']);

        // Riwayat & Pembatalan Pesanan Customer
        Route::get('/orders', [OrderController::class, 'index']);
        Route::get('/orders/{id}', [OrderController::class, 'show']);
        Route::post('/orders/{id}/cancel', [OrderController::class, 'cancel']);

        // Pembuatan Pembayaran QRIS Midtrans Sandbox (rate-limited)
        Route::post('/orders/{id}/payment', [PaymentController::class, 'store'])
            ->middleware('throttle:15,1');
    });

    // Status Pembayaran, Polling, Proxy Gambar QRIS & Notifikasi In-App (Customer / Admin / Super Admin)
    Route::middleware(['auth:sanctum', 'active'])->group(function () {
        Route::get('/orders/{id}/payment', [PaymentController::class, 'show']);
        Route::post('/orders/{id}/payment/refresh', [PaymentController::class, 'refresh'])
            ->middleware('throttle:20,1');
        Route::get('/orders/{id}/payment/qr', [PaymentController::class, 'qrImage']);

        // Notifikasi In-App Persisten (Ownership-isolated per akun)
        Route::get('/notifications', [NotificationController::class, 'index']);
        Route::get('/notifications/unread-count', [NotificationController::class, 'unreadCount']);
        Route::patch('/notifications/{id}/read', [NotificationController::class, 'markRead']);
        Route::post('/notifications/read-all', [NotificationController::class, 'markAllRead']);
    });

    // Webhook HTTP Notification Midtrans (verifikasi SHA-512 Signature Secret Key + GET Status server-side)
    Route::post('/payments/midtrans/notification', [MidtransWebhookController::class, 'notify'])
        ->middleware('throttle:60,1');

    // ----------------------------------------------------------------------
    // 4. ADMIN TOKO & SUPER ADMIN — PRODUK, KATEGORI, INVENTORI & VISIBILITAS PESANAN
    // ----------------------------------------------------------------------
    Route::middleware(['auth:sanctum', 'active', 'role:admin,super_admin'])->prefix('admin')->group(function () {
        Route::get('/ping', function () {
            return response()->json([
                'success' => true,
                'message' => 'Otorisasi Admin / Super Admin berhasil diverifikasi.',
            ]);
        });

        // Pengelolaan Kategori
        Route::get('/categories', [AdminCategoryController::class, 'index']);
        Route::post('/categories', [AdminCategoryController::class, 'store']);
        Route::put('/categories/{id}', [AdminCategoryController::class, 'update']);
        Route::patch('/categories/{id}', [AdminCategoryController::class, 'update']);
        Route::delete('/categories/{id}', [AdminCategoryController::class, 'destroy']);

        // Pengelolaan Produk & Foto Produk
        Route::get('/products', [AdminProductController::class, 'index']);
        Route::post('/products', [AdminProductController::class, 'store']);
        Route::get('/products/{id}', [AdminProductController::class, 'show']);
        Route::put('/products/{id}', [AdminProductController::class, 'update']);
        Route::patch('/products/{id}', [AdminProductController::class, 'update']);
        Route::patch('/products/{id}/status', [AdminProductController::class, 'updateStatus']);
        Route::delete('/products/{id}', [AdminProductController::class, 'destroy']);

        Route::post('/uploads/product-image', [AdminProductController::class, 'uploadImage']);
        Route::post('/products/{id}/image', [AdminProductController::class, 'uploadProductImage']);

        // Penyesuaian Stok Varian (Transaksional + Audit)
        Route::post('/variants/{id}/adjust-stock', [AdminProductController::class, 'adjustStock']);

        // Dashboard Operasional & Pengaturan Toko (Admin Toko & Super Admin)
        Route::get('/dashboard', [AdminDashboardController::class, 'show']);
        Route::get('/store-settings', [StoreSettingsController::class, 'show']);

        // Pengelolaan Pesanan & Click & Collect Fulfillment (Phase 6)
        Route::get('/orders', [AdminOrderController::class, 'index']);
        Route::get('/orders/{id}', [AdminOrderController::class, 'show']);
        Route::post('/orders/{id}/ready-for-pickup', [AdminOrderController::class, 'readyForPickup'])
            ->middleware('throttle:30,1');

        // Validasi & Konfirmasi Penyerahan Pickup Code (Rate-limited)
        Route::post('/pickups/validate', [AdminPickupController::class, 'validateCode'])
            ->middleware('throttle:10,1');
        Route::post('/pickups/complete', [AdminPickupController::class, 'complete'])
            ->middleware('throttle:15,1');
    });

    // ----------------------------------------------------------------------
    // 5. SUPER ADMIN ONLY — MANAJEMEN ADMIN TOKO, DASHBOARD BISNIS, LAPORAN & AUDIT
    // ----------------------------------------------------------------------
    Route::middleware(['auth:sanctum', 'active', 'role:super_admin'])->prefix('super-admin')->group(function () {
        Route::get('/ping', function () {
            return response()->json([
                'success' => true,
                'message' => 'Otorisasi Khusus Super Admin berhasil diverifikasi.',
            ]);
        });

        // Dashboard Bisnis & Audit Log Administratif
        Route::get('/dashboard', [SuperAdminDashboardController::class, 'show']);
        Route::get('/audit-logs', [SuperAdminDashboardController::class, 'auditLogs']);

        // Manajemen Akun Admin Toko
        Route::get('/admins', [StoreAdminManagementController::class, 'index']);
        Route::get('/admins/{id}', [StoreAdminManagementController::class, 'show']);
        Route::post('/admins', [StoreAdminManagementController::class, 'store']);
        Route::patch('/admins/{id}', [StoreAdminManagementController::class, 'update']);
        Route::patch('/admins/{id}/status', [StoreAdminManagementController::class, 'updateStatus']);
        Route::post('/admins/{id}/reset-password', [StoreAdminManagementController::class, 'resetPassword']);

        // Laporan Penjualan, Transaksi, Produk Terlaris, Inventori & Ekspor CSV/PDF
        Route::get('/reports/sales', [SuperAdminReportController::class, 'sales']);
        Route::get('/reports/sales/export', [SuperAdminReportController::class, 'export'])
            ->middleware('throttle:20,1');
        Route::get('/reports/transactions', [SuperAdminReportController::class, 'transactions']);
        Route::get('/reports/best-selling-products', [SuperAdminReportController::class, 'bestSellingProducts']);
        Route::get('/reports/inventory', [SuperAdminReportController::class, 'inventory']);

        // Pengaturan Toko Click & Collect Persisten
        Route::put('/store-settings', [StoreSettingsController::class, 'update']);
    });
});
