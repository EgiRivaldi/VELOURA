<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Support\Facades\DB;
use Throwable;

class HealthController extends Controller
{
    /**
     * Health check non-sensitif untuk memverifikasi kesiapan layanan API dan koneksi database.
     */
    public function show(): JsonResponse
    {
        try {
            DB::select('SELECT 1');

            return response()->json([
                'success' => true,
                'status' => 'ok',
                'service' => 'veloura-api',
                'database' => 'connected',
                'timestamp' => now()->toIso8601String(),
            ], 200);
        } catch (Throwable $e) {
            return response()->json([
                'success' => false,
                'status' => 'degraded',
                'service' => 'veloura-api',
                'database' => 'unavailable',
                'timestamp' => now()->toIso8601String(),
            ], 503);
        }
    }
}
