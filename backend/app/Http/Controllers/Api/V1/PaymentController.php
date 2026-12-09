<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Resources\Api\V1\OrderResource;
use App\Http\Resources\Api\V1\PaymentResource;
use App\Models\Order;
use App\Models\Payment;
use App\Services\Payment\MidtransException;
use App\Services\Payment\PaymentService;
use App\Services\Transaction\CheckoutDomainException;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Response;

class PaymentController extends Controller
{
    public function __construct(
        private readonly PaymentService $paymentService,
    ) {
    }

    /**
     * POST /api/v1/orders/{id}/payment
     * Membuat atau mengembalikan transaksi QRIS Midtrans Sandbox untuk pesanan Customer.
     * Nominal selalu berasal dari snapshot database orders.grand_total (mengabaikan input nominal dari klien).
     */
    public function store(Request $request, $id): JsonResponse
    {
        if (!ctype_digit((string) $id)) {
            return response()->json([
                'success' => false,
                'message' => 'Pesanan tidak ditemukan.',
            ], 404);
        }

        // Tolak secara eksplisit apabila klien mencoba memanipulasi gross_amount atau amount_to_pay
        if ($request->hasAny(['gross_amount', 'amount', 'amount_to_pay', 'grand_total'])) {
            return response()->json([
                'success' => false,
                'error_code' => 'amount_manipulation_rejected',
                'message' => 'Nominal pembayaran ditentukan oleh server dan tidak dapat diubah dari klien.',
            ], 422);
        }

        $order = Order::with(['items', 'user'])->find((int) $id);
        if (!$order) {
            return response()->json([
                'success' => false,
                'message' => 'Pesanan tidak ditemukan.',
            ], 404);
        }

        try {
            $idempotencyKey = trim((string) ($request->header('X-Idempotency-Key') ?: ''));
            $payment = $this->paymentService->initiateOrGetQrisPayment(
                $order,
                $request->user(),
                $idempotencyKey !== '' ? $idempotencyKey : null
            );

            $order->refresh()->load(['items', 'user', 'payment']);

            return response()->json([
                'success' => true,
                'message' => 'Transaksi pembayaran QRIS Midtrans Sandbox berhasil disiapkan.',
                'data' => [
                    'payment' => (new PaymentResource($payment))->resolve($request),
                    'order' => (new OrderResource($order))->resolve($request),
                ],
            ], $payment->wasRecentlyCreated ? 201 : 200);
        } catch (CheckoutDomainException $e) {
            return response()->json([
                'success' => false,
                'error_code' => $e->errorCode,
                'message' => $e->getMessage(),
                'data' => $e->data,
            ], $e->statusCode);
        } catch (MidtransException $e) {
            return response()->json([
                'success' => false,
                'error_code' => $e->errorCode,
                'message' => $e->getMessage(),
            ], $e->httpStatus);
        }
    }

    /**
     * GET /api/v1/orders/{id}/payment
     * Membaca status pembayaran lokal terbaru milik Customer atau Admin/Super Admin.
     */
    public function show(Request $request, $id): JsonResponse
    {
        if (!ctype_digit((string) $id)) {
            return response()->json([
                'success' => false,
                'message' => 'Pesanan tidak ditemukan.',
            ], 404);
        }

        $order = Order::with(['items', 'user', 'payment'])->find((int) $id);
        if (!$order) {
            return response()->json([
                'success' => false,
                'message' => 'Pesanan tidak ditemukan.',
            ], 404);
        }

        $user = $request->user();
        $isOwner = (int) $order->id_user === (int) $user->id_user;
        $isStaff = in_array($user->role, ['admin', 'super_admin'], true);
        if (!$isOwner && !$isStaff) {
            return response()->json([
                'success' => false,
                'error_code' => 'forbidden_order_access',
                'message' => 'Anda tidak memiliki izin melihat status pembayaran pesanan ini.',
            ], 403);
        }

        $payment = $order->payment;

        return response()->json([
            'success' => true,
            'message' => 'Status pembayaran berhasil dimuat.',
            'data' => [
                'payment' => $payment ? (new PaymentResource($payment))->resolve($request) : null,
                'order' => (new OrderResource($order))->resolve($request),
            ],
        ]);
    }

    /**
     * POST /api/v1/orders/{id}/payment/refresh
     * Memeriksa status pembayaran otoritatif ke Midtrans Core API GET /v2/{order_id}/status.
     */
    public function refresh(Request $request, $id): JsonResponse
    {
        if (!ctype_digit((string) $id)) {
            return response()->json([
                'success' => false,
                'message' => 'Pesanan tidak ditemukan.',
            ], 404);
        }

        $order = Order::with(['items', 'user'])->find((int) $id);
        if (!$order) {
            return response()->json([
                'success' => false,
                'message' => 'Pesanan tidak ditemukan.',
            ], 404);
        }

        $user = $request->user();
        $isOwner = (int) $order->id_user === (int) $user->id_user;
        $isStaff = in_array($user->role, ['admin', 'super_admin'], true);
        if (!$isOwner && !$isStaff) {
            return response()->json([
                'success' => false,
                'error_code' => 'forbidden_order_access',
                'message' => 'Anda tidak memiliki izin memeriksa status pembayaran pesanan ini.',
            ], 403);
        }

        $payment = Payment::where('id_order', $order->id_order)
            ->orderByDesc('id_payment')
            ->first();

        if (!$payment) {
            return response()->json([
                'success' => false,
                'error_code' => 'payment_not_initiated',
                'message' => 'Pembayaran QRIS belum dibuat untuk pesanan ini.',
            ], 404);
        }

        try {
            $updatedPayment = $this->paymentService->refreshPaymentStatus($payment, 'poll');
            $order->refresh()->load(['items', 'user', 'payment']);

            return response()->json([
                'success' => true,
                'message' => 'Status pembayaran berhasil diperbarui dari Midtrans.',
                'data' => [
                    'payment' => (new PaymentResource($updatedPayment))->resolve($request),
                    'order' => (new OrderResource($order))->resolve($request),
                ],
            ]);
        } catch (MidtransException $e) {
            return response()->json([
                'success' => false,
                'error_code' => $e->errorCode,
                'message' => $e->getMessage(),
            ], $e->httpStatus);
        }
    }

    /**
     * GET /api/v1/orders/{id}/payment/qr
     * Proxy gambar QRIS terautentikasi milik pesanan (anti-SSRF, allowlist host Midtrans, tanpa kebocoran Server Key).
     */
    public function qrImage(Request $request, $id): Response|JsonResponse
    {
        if (!ctype_digit((string) $id)) {
            return response()->json([
                'success' => false,
                'message' => 'Pesanan tidak ditemukan.',
            ], 404);
        }

        $order = Order::find((int) $id);
        if (!$order) {
            return response()->json([
                'success' => false,
                'message' => 'Pesanan tidak ditemukan.',
            ], 404);
        }

        try {
            $image = $this->paymentService->fetchAuthorizedQrImage($order, $request->user());

            return response($image['bytes'], 200, [
                'Content-Type' => $image['content_type'],
                'X-Content-Type-Options' => 'nosniff',
                'Cache-Control' => 'private, max-age=300',
            ]);
        } catch (CheckoutDomainException $e) {
            return response()->json([
                'success' => false,
                'error_code' => $e->errorCode,
                'message' => $e->getMessage(),
            ], $e->statusCode);
        } catch (MidtransException $e) {
            return response()->json([
                'success' => false,
                'error_code' => $e->errorCode,
                'message' => $e->getMessage(),
            ], $e->httpStatus);
        }
    }
}
