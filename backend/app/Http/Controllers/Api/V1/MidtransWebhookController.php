<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Services\Payment\PaymentService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class MidtransWebhookController extends Controller
{
    public function __construct(
        private readonly PaymentService $paymentService,
    ) {
    }

    /**
     * POST /api/v1/payments/midtrans/notification
     * Menerima HTTP notification Midtrans, memverifikasi SHA-512 dengan Signature Secret Key,
     * lalu memverifikasi status otoritatif server-side melalui GET /v2/{order_id}/status.
     */
    public function notify(Request $request): JsonResponse
    {
        $result = $this->paymentService->handleWebhookNotification($request->all());

        return response()->json([
            'success' => $result['http_status'] >= 200 && $result['http_status'] < 300,
            'status' => $result['status'],
            'message' => $result['message'],
        ], $result['http_status']);
    }
}
