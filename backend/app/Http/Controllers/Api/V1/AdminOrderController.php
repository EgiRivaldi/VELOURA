<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Resources\Api\V1\OrderResource;
use App\Models\Order;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Validator;

class AdminOrderController extends Controller
{
    private const DEFAULT_PER_PAGE = 20;
    private const MAX_PER_PAGE = 50;

    /**
     * Daftar pesanan nyata untuk Admin Toko & Super Admin (read-only pada Phase 4).
     * Pesanan pending/unpaid/cancelled/expired TIDAK dihitung sebagai pendapatan terverifikasi.
     */
    public function index(Request $request): JsonResponse
    {
        $validator = Validator::make($request->query(), [
            'per_page' => 'nullable|integer|min:1|max:' . self::MAX_PER_PAGE,
            'page' => 'nullable|integer|min:1',
            'status' => 'nullable|string|in:menunggu_pembayaran,dibayar,diproses,siap_diambil,selesai,dibatalkan,kedaluwarsa',
            'search' => 'nullable|string|max:100',
        ]);

        if ($validator->fails()) {
            return response()->json([
                'success' => false,
                'message' => 'Parameter filter pesanan admin tidak valid.',
                'errors' => $validator->errors(),
            ], 422);
        }

        $query = Order::with(['items', 'user'])->orderByDesc('id_order');

        if ($request->filled('status')) {
            $query->where('order_status', (string) $request->input('status'));
        }

        if ($request->filled('search')) {
            $keyword = trim((string) $request->input('search'));
            $query->where(function ($q) use ($keyword) {
                $q->where('invoice_number', 'like', "%{$keyword}%")
                    ->orWhereHas('user', fn ($uq) => $uq->where('full_name', 'like', "%{$keyword}%")
                        ->orWhere('email', 'like', "%{$keyword}%"));
            });
        }

        $perPage = (int) $request->input('per_page', self::DEFAULT_PER_PAGE);
        $orders = $query->paginate($perPage);

        // Hanya pesanan dengan payment_status = 'paid' yang boleh dihitung sebagai pendapatan terverifikasi
        $verifiedRevenue = (int) Order::where('payment_status', Order::PAYMENT_PAID)->sum('grand_total');
        $paidOrdersCount = Order::where('payment_status', Order::PAYMENT_PAID)->count();
        $pendingPaymentCount = Order::where('order_status', Order::STATUS_PENDING_PAYMENT)->count();
        $processingCount = Order::where('order_status', Order::STATUS_PROCESSING)->count();
        $readyPickupCount = Order::where('order_status', Order::STATUS_READY_PICKUP)->count();
        $completedCount = Order::where('order_status', Order::STATUS_COMPLETED)->count();
        $cancelledOrExpiredCount = Order::whereIn('order_status', [
            Order::STATUS_CANCELLED,
            Order::STATUS_EXPIRED,
        ])->count();

        $data = $orders->getCollection()
            ->map(fn (Order $order) => (new OrderResource($order))->resolve($request))
            ->values();

        return response()->json([
            'success' => true,
            'message' => 'Daftar pesanan nyata berhasil dimuat.',
            'data' => $data,
            'summary' => [
                'total_orders' => Order::count(),
                'pending_payment_count' => $pendingPaymentCount,
                'paid_orders_count' => $paidOrdersCount,
                'processing_count' => $processingCount,
                'ready_pickup_count' => $readyPickupCount,
                'completed_count' => $completedCount,
                'cancelled_or_expired_count' => $cancelledOrExpiredCount,
                'verified_revenue' => $verifiedRevenue,
            ],
            'meta' => [
                'current_page' => $orders->currentPage(),
                'last_page' => $orders->lastPage(),
                'per_page' => $orders->perPage(),
                'total' => $orders->total(),
            ],
        ]);
    }

    /**
     * Detail satu pesanan untuk Admin Toko & Super Admin (read-only pada Phase 4).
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

        return response()->json([
            'success' => true,
            'message' => 'Detail pesanan admin berhasil dimuat.',
            'data' => (new OrderResource($order))->resolve($request),
        ]);
    }
}
