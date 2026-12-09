<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Resources\Api\V1\OrderResource;
use App\Models\Order;
use App\Services\Transaction\CheckoutDomainException;
use App\Services\Transaction\OrderReservationService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Validator;

class OrderController extends Controller
{
    private const DEFAULT_PER_PAGE = 15;
    private const MAX_PER_PAGE = 50;

    public function __construct(
        private readonly OrderReservationService $reservationService,
    ) {
    }

    /**
     * Daftar riwayat pesanan milik Customer yang sedang login (terpaginasi & dapat difilter status).
     */
    public function index(Request $request): JsonResponse
    {
        $validator = Validator::make($request->query(), [
            'per_page' => 'nullable|integer|min:1|max:' . self::MAX_PER_PAGE,
            'page' => 'nullable|integer|min:1',
            'status' => 'nullable|string|in:menunggu_pembayaran,dibayar,diproses,siap_diambil,selesai,dibatalkan,kedaluwarsa',
        ]);

        if ($validator->fails()) {
            return response()->json([
                'success' => false,
                'message' => 'Parameter query pesanan tidak valid.',
                'errors' => $validator->errors(),
            ], 422);
        }

        $query = Order::with(['items', 'user', 'payment'])
            ->where('id_user', $request->user()->id_user)
            ->orderByDesc('id_order');

        if ($request->filled('status')) {
            $query->where('order_status', (string) $request->input('status'));
        }

        $perPage = (int) $request->input('per_page', self::DEFAULT_PER_PAGE);
        $orders = $query->paginate($perPage);

        $data = $orders->getCollection()
            ->map(fn (Order $order) => (new OrderResource($order))->resolve($request))
            ->values();

        return response()->json([
            'success' => true,
            'message' => 'Riwayat pesanan berhasil dimuat.',
            'data' => $data,
            'meta' => [
                'current_page' => $orders->currentPage(),
                'last_page' => $orders->lastPage(),
                'per_page' => $orders->perPage(),
                'total' => $orders->total(),
            ],
        ]);
    }

    /**
     * Detail satu pesanan milik Customer (wajib validasi kepemilikan di backend).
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

        if ((int) $order->id_user !== (int) $request->user()->id_user) {
            return response()->json([
                'success' => false,
                'error_code' => 'forbidden_order_access',
                'message' => 'Anda tidak memiliki izin mengakses pesanan akun lain.',
            ], 403);
        }

        return response()->json([
            'success' => true,
            'message' => 'Detail pesanan berhasil dimuat.',
            'data' => (new OrderResource($order))->resolve($request),
        ]);
    }

    /**
     * Pembatalan pesanan unpaid oleh Customer pemilik pesanan (idempotent).
     */
    public function cancel(Request $request, $id): JsonResponse
    {
        if (!ctype_digit((string) $id)) {
            return response()->json([
                'success' => false,
                'message' => 'Pesanan tidak ditemukan.',
            ], 404);
        }

        $validator = Validator::make($request->all(), [
            'reason' => ['nullable', 'string', 'max:255'],
        ]);

        if ($validator->fails()) {
            return response()->json([
                'success' => false,
                'message' => 'Alasan pembatalan tidak valid.',
                'errors' => $validator->errors(),
            ], 422);
        }

        try {
            $reason = trim((string) ($request->input('reason') ?: 'Dibatalkan oleh pelanggan'));
            $result = $this->reservationService->cancelOrder((int) $id, $request->user(), $reason);

            return response()->json([
                'success' => true,
                'message' => $result['already_cancelled']
                    ? 'Pesanan sudah dibatalkan sebelumnya.'
                    : 'Pesanan berhasil dibatalkan dan reservasi stok telah dilepaskan.',
                'already_cancelled' => $result['already_cancelled'],
                'data' => (new OrderResource($result['order']))->resolve($request),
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
}
