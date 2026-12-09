<?php

use App\Http\Controllers\Api\V1\AdminCategoryController;
use App\Http\Controllers\Api\V1\AdminProductController;
use App\Http\Controllers\Api\V1\AuthController;
use App\Http\Controllers\Api\V1\CategoryController;
use App\Http\Controllers\Api\V1\HealthController;
use App\Http\Controllers\Api\V1\ProductController;
use App\Http\Controllers\Api\V1\ProductMediaController;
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
    // 3. ADMIN TOKO & SUPER ADMIN — PRODUK, KATEGORI & INVENTORI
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
    });

    // ----------------------------------------------------------------------
    // 4. SUPER ADMIN ONLY
    // ----------------------------------------------------------------------
    Route::middleware(['auth:sanctum', 'active', 'role:super_admin'])->prefix('super-admin')->group(function () {
        Route::get('/ping', function () {
            return response()->json([
                'success' => true,
                'message' => 'Otorisasi Khusus Super Admin berhasil diverifikasi.',
            ]);
        });
    });
});
