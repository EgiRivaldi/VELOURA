<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Services\Analytics\SalesAnalyticsService;
use Illuminate\Http\JsonResponse;

class AdminDashboardController extends Controller
{
    public function __construct(
        private readonly SalesAnalyticsService $analyticsService,
    ) {
    }

    public function show(): JsonResponse
    {
        return response()->json([
            'success' => true,
            'message' => 'Dashboard operasional Admin Toko berhasil dimuat.',
            'data' => $this->analyticsService->adminOperationalDashboard(),
        ]);
    }
}
