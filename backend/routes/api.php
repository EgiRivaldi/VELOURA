<?php

use App\Http\Controllers\Api\V1\AuthController;
use App\Http\Controllers\Api\V1\CategoryController;
use App\Http\Controllers\Api\V1\HealthController;
use App\Http\Controllers\Api\V1\ProductController;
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
    });

    Route::middleware('auth:sanctum')->group(function () {
        Route::get('/auth/me', [AuthController::class, 'me']);
        Route::post('/auth/logout', [AuthController::class, 'logout']);
    });

    // ----------------------------------------------------------------------
    // 2. KATALOG PRODUK & KATEGORI (PUBLIC)
    // ----------------------------------------------------------------------
    Route::get('/categories', [CategoryController::class, 'index']);
    Route::get('/categories/{id}', [CategoryController::class, 'show']);
    Route::get('/products', [ProductController::class, 'index']);
    Route::get('/products/{id}', [ProductController::class, 'show']);

    // ----------------------------------------------------------------------
    // 3. ROLE-BASED ACCESS CONTROL ENDPOINTS
    // ----------------------------------------------------------------------
    Route::middleware(['auth:sanctum', 'role:admin,super_admin'])->prefix('admin')->group(function () {
        Route::get('/ping', function () {
            return response()->json([
                'success' => true,
                'message' => 'Otorisasi Admin / Super Admin berhasil diverifikasi.',
            ]);
        });
    });

    Route::middleware(['auth:sanctum', 'role:super_admin'])->prefix('super-admin')->group(function () {
        Route::get('/ping', function () {
            return response()->json([
                'success' => true,
                'message' => 'Otorisasi Khusus Super Admin berhasil diverifikasi.',
            ]);
        });
    });
});
