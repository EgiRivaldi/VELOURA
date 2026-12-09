<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Resources\Api\V1\OrderResource;
use App\Services\Fulfillment\ClickCollectFulfillmentService;
use App\Services\Transaction\CheckoutDomainException;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Validator;

class AdminPickupController extends Controller
{
    public function __construct(
        private readonly ClickCollectFulfillmentService $fulfillmentService,
    ) {
    }

    /**
     * POST /api/v1/admin/pickups/validate
     * Validasi Pickup Code tanpa langsung menyelesaikan pesanan.
     * Mengembalikan informasi minimum pesanan + confirmation_token untuk konfirmasi penyerahan.
     */
    public function validateCode(Request $request): JsonResponse
    {
        $validator = Validator::make($request->all(), [
            'pickup_code' => 'required|string|min:6|max:20',
        ]);

        if ($validator->fails()) {
            return response()->json([
                'success' => false,
                'error_code' => 'invalid_pickup_code_format',
                'message' => 'Masukkan kode pengambilan dengan format yang benar (contoh: VLR-7K4P9Q).',
                'errors' => $validator->errors(),
            ], 422);
        }

        try {
            $result = $this->fulfillmentService->validatePickupCode(
                (string) $request->input('pickup_code'),
                $request->user()
            );

            $order = $result['order'];
            $isSandbox = ($order->payment?->gateway_environment ?? 'sandbox') !== 'production';

            return response()->json([
                'success' => true,
                'message' => 'Kode pengambilan valid. Periksa barang dan konfirmasi penyerahan kepada pelanggan.',
                'data' => [
                    'confirmation_token' => $result['confirmation_token'],
                    'validated_at' => $result['validated_at'],
                    'order' => [
                        'id_order' => (int) $order->id_order,
                        'invoice_number' => (string) $order->invoice_number,
                        'customer_name' => (string) ($order->user?->full_name ?? ''),
                        'payment_status' => (string) $order->payment_status,
                        'order_status' => (string) $order->order_status,
                        'payment_method' => 'QRIS',
                        'grand_total' => (int) $order->grand_total,
                        'is_sandbox' => $isSandbox,
                        'items' => $order->items->map(fn ($item) => [
                            'id_order_item' => (int) $item->id_order_item,
                            'id_order' => (int) $item->id_order,
                            'id_product' => (int) $item->id_product,
                            'product_name' => (string) ($item->product_name_snapshot ?: 'Produk'),
                            'selected_size' => (string) $item->selected_size,
                            'selected_color' => (string) $item->selected_color,
                            'quantity' => (int) $item->quantity,
                            'price_at_purchase' => (int) $item->price_at_purchase,
                        ])->values(),
                    ],
                ],
            ]);
        } catch (CheckoutDomainException $e) {
            return response()->json([
                'success' => false,
                'error_code' => $e->errorCode,
                'message' => $e->getMessage(),
            ], $e->statusCode);
        }
    }

    /**
     * POST /api/v1/admin/pickups/complete
     * Konfirmasi penyerahan barang Click & Collect secara atomik -> status Selesai.
     */
    public function complete(Request $request): JsonResponse
    {
        $validator = Validator::make($request->all(), [
            'id_order' => 'required|integer|min:1',
            'pickup_code' => 'required|string|min:6|max:20',
            'confirmation_token' => 'required|string|min:20|max:128',
        ]);

        if ($validator->fails()) {
            return response()->json([
                'success' => false,
                'error_code' => 'invalid_completion_payload',
                'message' => 'Data konfirmasi pengambilan tidak lengkap.',
                'errors' => $validator->errors(),
            ], 422);
        }

        try {
            $order = $this->fulfillmentService->completePickupHandover(
                orderId: (int) $request->input('id_order'),
                rawCode: (string) $request->input('pickup_code'),
                confirmationToken: (string) $request->input('confirmation_token'),
                admin: $request->user()
            );

            return response()->json([
                'success' => true,
                'message' => 'Penyerahan barang berhasil dikonfirmasi. Pesanan kini berstatus Selesai.',
                'data' => (new OrderResource($order))->resolve($request),
            ]);
        } catch (CheckoutDomainException $e) {
            return response()->json([
                'success' => false,
                'error_code' => $e->errorCode,
                'message' => $e->getMessage(),
            ], $e->statusCode);
        }
    }
}
