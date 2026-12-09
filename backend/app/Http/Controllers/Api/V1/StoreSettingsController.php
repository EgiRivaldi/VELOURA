<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Services\Store\StoreSettingsService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Validator;

class StoreSettingsController extends Controller
{
    public function __construct(
        private readonly StoreSettingsService $storeSettingsService,
    ) {
    }

    /**
     * GET /api/v1/store/info (Publik — aman untuk Customer Checkout & Tiket Pengambilan).
     */
    public function publicInfo(): JsonResponse
    {
        return response()->json([
            'success' => true,
            'data' => $this->storeSettingsService->publicStoreInfo(),
        ]);
    }

    /**
     * GET /api/v1/admin/store-settings (Admin Toko & Super Admin).
     */
    public function show(): JsonResponse
    {
        return response()->json([
            'success' => true,
            'data' => $this->storeSettingsService->adminSettingsPayload(),
        ]);
    }

    /**
     * PUT /api/v1/super-admin/store-settings (Khusus Super Admin).
     */
    public function update(Request $request): JsonResponse
    {
        $validator = Validator::make($request->all(), [
            'store_name' => 'required|string|min:2|max:120',
            'pickup_address' => 'nullable|string|max:500',
            'contact_phone' => 'nullable|string|max:40',
            'contact_email' => 'nullable|email:rfc|max:120',
            'operating_hours' => 'nullable|string|max:200',
            'pickup_instructions' => 'nullable|string|max:1000',
            'low_stock_threshold' => 'nullable|integer|min:1|max:1000',
        ]);

        if ($validator->fails()) {
            return response()->json([
                'success' => false,
                'message' => 'Validasi pengaturan toko gagal.',
                'errors' => $validator->errors(),
            ], 422);
        }

        $updated = $this->storeSettingsService->updateSettings(
            $request->only([
                'store_name',
                'pickup_address',
                'contact_phone',
                'contact_email',
                'operating_hours',
                'pickup_instructions',
                'low_stock_threshold',
            ]),
            $request->user(),
            $request->ip()
        );

        return response()->json([
            'success' => true,
            'message' => 'Pengaturan toko Click & Collect berhasil disimpan.',
            'data' => $updated,
        ]);
    }
}
