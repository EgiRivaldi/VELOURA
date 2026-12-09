<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Resources\Api\V1\OrderResource;
use App\Services\Transaction\CheckoutDomainException;
use App\Services\Transaction\OrderReservationService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Validator;

class CheckoutController extends Controller
{
    public function __construct(
        private readonly OrderReservationService $reservationService,
    ) {
    }

    /**
     * Pratinjau checkout dengan kalkulasi harga & validasi stok murni di backend.
     */
    public function preview(Request $request): JsonResponse
    {
        $validator = Validator::make($request->all(), [
            'cart_item_ids' => ['nullable', 'array'],
            'cart_item_ids.*' => ['integer', 'min:1'],
        ]);

        if ($validator->fails()) {
            return response()->json([
                'success' => false,
                'message' => 'Parameter pratinjau checkout tidak valid.',
                'errors' => $validator->errors(),
            ], 422);
        }

        try {
            $cartItemIds = $request->has('cart_item_ids')
                ? $request->input('cart_item_ids')
                : null;
            $preview = $this->reservationService->previewCheckout($request->user(), $cartItemIds);

            return response()->json([
                'success' => true,
                'message' => 'Ringkasan checkout berhasil dihitung.',
                'data' => $preview,
            ]);
        } catch (CheckoutDomainException $e) {
            return response()->json([
                'success' => false,
                'error_code' => $e->errorCode,
                'message' => $e->getMessage(),
                'data' => $e->data,
            ], $e->statusCode);
        }
    }

    /**
     * Konfirmasi checkout atomik dengan idempotency key & reservasi stok.
     * Catatan keamanan: mengabaikan subtotal/harga/total yang dikirim klien dan selalu menghitung ulang di server.
     */
    public function store(Request $request): JsonResponse
    {
        $validator = Validator::make($request->all(), [
            'cart_item_ids' => ['nullable', 'array'],
            'cart_item_ids.*' => ['integer', 'min:1'],
            'payment_method' => ['nullable', 'string', 'max:30'],
            'notes' => ['nullable', 'string', 'max:255'],
            'expected_grand_total' => ['nullable', 'integer', 'min:0'],
            'idempotency_key' => ['nullable', 'string', 'max:100'],
        ]);

        if ($validator->fails()) {
            return response()->json([
                'success' => false,
                'message' => 'Data checkout tidak valid.',
                'errors' => $validator->errors(),
            ], 422);
        }

        $idempotencyKey = trim((string) (
            $request->header('X-Idempotency-Key') ?: $request->input('idempotency_key', '')
        ));

        try {
            $result = $this->reservationService->checkout(
                $request->user(),
                $request->only(['cart_item_ids', 'payment_method', 'notes', 'expected_grand_total']),
                $idempotencyKey
            );

            return response()->json([
                'success' => true,
                'message' => $result['replayed']
                    ? 'Pesanan yang sama telah dibuat sebelumnya (idempotent replay).'
                    : 'Pesanan berhasil dibuat. Stok telah direservasi sementara menunggu pembayaran QRIS.',
                'idempotent_replay' => $result['replayed'],
                'data' => (new OrderResource($result['order']))->resolve($request),
            ], $result['replayed'] ? 200 : 201);
        } catch (CheckoutDomainException $e) {
            return response()->json([
                'success' => false,
                'error_code' => $e->errorCode,
                'message' => $e->getMessage(),
                'data' => $e->data,
            ], $e->statusCode);
        }
    }
}
