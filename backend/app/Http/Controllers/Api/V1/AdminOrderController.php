<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Resources\Api\V1\OrderResource;
use App\Models\Order;
use App\Services\Fulfillment\ClickCollectFulfillmentService;
use App\Services\Transaction\CheckoutDomainException;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Validator;

class AdminOrderController extends Controller
{
    private const DEFAULT_PER_PAGE = 20;
    private const MAX_PER_PAGE = 50;

    public function __construct(
        private readonly ClickCollectFulfillmentService $fulfillmentService,
    ) {
    }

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

        $query = Order::with(['items', 'user', 'payment', 'preparedByAdmin', 'handedOverByAdmin', 'admin'])
            ->orderByDesc('id_order');

        if ($request->filled('status')) {
            $status = (string) $request->input('status');
            if ($status === Order::STATUS_PROCESSING || $status === Order::STATUS_PAID) {
                $query->whereIn('order_status', [Order::STATUS_PAID, Order::STATUS_PROCESSING]);
            } else {
                $query->where('order_status', $status);
            }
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

        // Isolasi Sandbox vs Production:
        // Transaksi Sandbox TIDAK BOLEH dihitung sebagai pendapatan nyata (verified_revenue).
        $sandboxPaidQuery = Order::where('payment_status', Order::PAYMENT_PAID)
            ->whereHas('payments', fn ($pq) => $pq->where('gateway_environment', 'sandbox'));
        $sandboxSettledRevenue = (int) (clone $sandboxPaidQuery)->sum('grand_total');
        $sandboxSettledCount = (clone $sandboxPaidQuery)->count();

        $productionPaidQuery = Order::where('payment_status', Order::PAYMENT_PAID)
            ->whereDoesntHave('payments', fn ($pq) => $pq->where('gateway_environment', 'sandbox'));
        $verifiedRevenue = (int) (clone $productionPaidQuery)->sum('grand_total');
        $paidOrdersCount = (clone $productionPaidQuery)->count();

        $pendingPaymentCount = Order::where('order_status', Order::STATUS_PENDING_PAYMENT)->count();
        $processingCount = Order::whereIn('order_status', [Order::STATUS_PAID, Order::STATUS_PROCESSING])->count();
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
                'sandbox_settled_count' => $sandboxSettledCount,
                'sandbox_settled_revenue' => $sandboxSettledRevenue,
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

        $order = Order::with(['items', 'user', 'payment', 'preparedByAdmin', 'handedOverByAdmin', 'admin'])->find((int) $id);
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

    /**
     * POST /api/v1/admin/orders/{id}/ready-for-pickup
     * Menandai pesanan yang telah lunas & inventory-committed menjadi Siap Diambil
     * serta menerbitkan Pickup Code aman untuk Customer pemilik pesanan.
     */
    public function readyForPickup(Request $request, $id): JsonResponse
    {
        if (!ctype_digit((string) $id)) {
            return response()->json([
                'success' => false,
                'message' => 'Pesanan tidak ditemukan.',
            ], 404);
        }

        try {
            $order = $this->fulfillmentService->markReadyForPickup((int) $id, $request->user());

            return response()->json([
                'success' => true,
                'message' => 'Pesanan ditandai Siap Diambil dan Kode Pengambilan unik telah diterbitkan untuk pelanggan.',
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
