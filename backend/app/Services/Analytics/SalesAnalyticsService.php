<?php

namespace App\Services\Analytics;

use App\Models\Order;
use App\Models\Payment;
use App\Models\Product;
use App\Models\ProductVariant;
use App\Models\StockAdjustment;
use App\Models\User;
use App\Services\Store\StoreSettingsService;
use Carbon\Carbon;
use Illuminate\Support\Facades\DB;

/**
 * Layanan analitik & pelaporan bisnis nyata berbasis MariaDB.
 *
 * Aturan Pelaporan Keuangan:
 * - Sumber kebenaran finansial: tabel `payments` dengan `attempt_status = 'settled'` dan `payment_status = 'paid'`.
 * - Pemisahan mutlak environment `sandbox` vs `production` (tidak pernah dicampur).
 * - Transaksi historis tanpa payment gateway terverifikasi diklasifikasikan sebagai `legacy_unverified` (BUKAN Production).
 * - Batas periode bisnis menggunakan zona waktu Asia/Jakarta (WIB) yang dikonversi ke interval half-open UTC [start, end).
 * - Seluruh nominal menggunakan integer Rupiah tanpa floating-point.
 */
class SalesAnalyticsService
{
    private const BUSINESS_TZ = 'Asia/Jakarta';
    private const MAX_CUSTOM_DAYS = 366;

    public function __construct(
        private readonly StoreSettingsService $storeSettingsService,
    ) {
    }

    /**
     * Resolusi periode WIB -> interval UTC half-open [start_utc, end_utc) beserta periode pembanding setara.
     *
     * @return array{
     *   period: string,
     *   timezone: string,
     *   start_wib: string,
     *   end_wib: string,
     *   start_utc: Carbon,
     *   end_utc: Carbon,
     *   prev_start_utc: Carbon,
     *   prev_end_utc: Carbon,
     *   grouping: string
     * }
     */
    public function resolvePeriod(
        string $period = 'month',
        ?string $startDate = null,
        ?string $endDate = null,
        ?string $requestedGrouping = null
    ): array {
        $nowWib = Carbon::now(self::BUSINESS_TZ);

        switch ($period) {
            case 'today':
                $startWib = $nowWib->copy()->startOfDay();
                $endWib = $startWib->copy()->addDay();
                $defaultGroup = 'daily';
                break;
            case '7d':
                $startWib = $nowWib->copy()->subDays(6)->startOfDay();
                $endWib = $nowWib->copy()->addDay()->startOfDay();
                $defaultGroup = 'daily';
                break;
            case 'year':
                $startWib = $nowWib->copy()->startOfYear();
                $endWib = $nowWib->copy()->addDay()->startOfDay();
                $defaultGroup = 'monthly';
                break;
            case 'custom':
                if (!$startDate || !$endDate) {
                    throw new \InvalidArgumentException('Tanggal mulai dan tanggal akhir wajib diisi untuk periode custom.');
                }
                $startWib = Carbon::createFromFormat('Y-m-d', $startDate, self::BUSINESS_TZ)->startOfDay();
                $endInclusive = Carbon::createFromFormat('Y-m-d', $endDate, self::BUSINESS_TZ)->startOfDay();
                if ($endInclusive->lt($startWib)) {
                    throw new \InvalidArgumentException('Tanggal akhir tidak boleh lebih awal dari tanggal mulai.');
                }
                $daySpan = (int) $startWib->diffInDays($endInclusive) + 1;
                if ($daySpan > self::MAX_CUSTOM_DAYS) {
                    throw new \InvalidArgumentException('Rentang tanggal maksimal adalah 366 hari.');
                }
                $endWib = $endInclusive->copy()->addDay();
                $defaultGroup = $daySpan <= 31 ? 'daily' : ($daySpan <= 120 ? 'weekly' : 'monthly');
                break;
            case 'month':
            default:
                $period = 'month';
                $startWib = $nowWib->copy()->startOfMonth();
                $endWib = $nowWib->copy()->addDay()->startOfDay();
                $defaultGroup = 'daily';
                break;
        }

        $grouping = in_array($requestedGrouping, ['daily', 'weekly', 'monthly'], true)
            ? $requestedGrouping
            : $defaultGroup;

        $startUtc = $startWib->copy()->utc();
        $endUtc = $endWib->copy()->utc();
        $durationSeconds = max(1, (int) $startUtc->diffInSeconds($endUtc));
        $prevEndUtc = $startUtc->copy();
        $prevStartUtc = $startUtc->copy()->subSeconds($durationSeconds);

        return [
            'period' => $period,
            'timezone' => self::BUSINESS_TZ,
            'start_wib' => $startWib->format('Y-m-d'),
            'end_wib' => $endWib->copy()->subSecond()->format('Y-m-d'),
            'start_utc' => $startUtc,
            'end_utc' => $endUtc,
            'prev_start_utc' => $prevStartUtc,
            'prev_end_utc' => $prevEndUtc,
            'grouping' => $grouping,
        ];
    }

    /**
     * Dashboard operasional Admin Toko (agregasi langsung dari database, tidak bergantung pagination).
     */
    public function adminOperationalDashboard(): array
    {
        $threshold = $this->storeSettingsService->lowStockThreshold();

        $activeProducts = Product::where('is_available', true)->count();
        $inactiveProducts = Product::where('is_available', false)->count();
        $outOfStockProducts = Product::where('is_available', true)
            ->where(function ($q) {
                $q->whereDoesntHave('variants', fn ($vq) => $vq->where('is_active', true)->whereRaw('(stock - reserved_stock) > 0'))
                    ->where('stock', '<=', 0);
            })->count();

        $lowStockVariants = ProductVariant::with('product:id_product,product_name,is_available')
            ->where('is_active', true)
            ->whereRaw('(stock - reserved_stock) <= ?', [$threshold])
            ->orderByRaw('(stock - reserved_stock) ASC')
            ->limit(15)
            ->get()
            ->map(fn (ProductVariant $v) => [
                'id_variant' => (int) $v->id_variant,
                'id_product' => (int) $v->id_product,
                'product_name' => (string) ($v->product?->product_name ?? 'Produk'),
                'sku' => (string) ($v->sku ?? ''),
                'color' => (string) $v->color,
                'size' => (string) $v->size,
                'physical_stock' => (int) $v->stock,
                'reserved_stock' => (int) $v->reserved_stock,
                'available_stock' => max(0, (int) $v->stock - (int) $v->reserved_stock),
            ])
            ->values()
            ->all();

        $lowStockCount = ProductVariant::where('is_active', true)
            ->whereRaw('(stock - reserved_stock) <= ?', [$threshold])
            ->count();

        $pendingPayment = Order::where('order_status', Order::STATUS_PENDING_PAYMENT)->count();
        $needPrep = Order::whereIn('order_status', [Order::STATUS_PAID, Order::STATUS_PROCESSING])->count();
        $readyPickup = Order::where('order_status', Order::STATUS_READY_PICKUP)->count();
        $completed = Order::where('order_status', Order::STATUS_COMPLETED)->count();

        // Pendapatan Production vs Sandbox terisolasi penuh
        $prodRevenue = (int) Payment::where('attempt_status', Payment::ATTEMPT_SETTLED)
            ->where('payment_status', Order::PAYMENT_PAID)
            ->where('gateway_environment', 'production')
            ->sum('amount_to_pay');
        $prodCount = Payment::where('attempt_status', Payment::ATTEMPT_SETTLED)
            ->where('payment_status', Order::PAYMENT_PAID)
            ->where('gateway_environment', 'production')
            ->count();

        $sandboxRevenue = (int) Payment::where('attempt_status', Payment::ATTEMPT_SETTLED)
            ->where('payment_status', Order::PAYMENT_PAID)
            ->where('gateway_environment', 'sandbox')
            ->sum('amount_to_pay');
        $sandboxCount = Payment::where('attempt_status', Payment::ATTEMPT_SETTLED)
            ->where('payment_status', Order::PAYMENT_PAID)
            ->where('gateway_environment', 'sandbox')
            ->count();

        $recentInventory = StockAdjustment::with(['product:id_product,product_name', 'variant:id_variant,sku,color,size', 'admin:id_user,full_name'])
            ->orderByDesc('id_adjustment')
            ->limit(10)
            ->get()
            ->map(fn (StockAdjustment $adj) => [
                'id_adjustment' => (int) $adj->id_adjustment,
                'product_name' => (string) ($adj->product?->product_name ?? 'Produk'),
                'variant_label' => $adj->variant ? "{$adj->variant->color} / {$adj->variant->size}" : '-',
                'previous_stock' => (int) $adj->previous_stock,
                'new_stock' => (int) $adj->new_stock,
                'delta' => (int) $adj->delta,
                'reason' => (string) ($adj->reason ?? ''),
                'actor_name' => (string) ($adj->admin?->full_name ?? 'Sistem'),
                'created_at' => $adj->created_at?->copy()->utc()->toIso8601String(),
            ])
            ->values()
            ->all();

        return [
            'products' => [
                'active' => $activeProducts,
                'inactive' => $inactiveProducts,
                'out_of_stock' => $outOfStockProducts,
                'low_stock_variants_count' => $lowStockCount,
                'low_stock_threshold' => $threshold,
                'low_stock_variants' => $lowStockVariants,
            ],
            'orders' => [
                'total' => Order::count(),
                'menunggu_pembayaran' => $pendingPayment,
                'perlu_disiapkan' => $needPrep,
                'siap_diambil' => $readyPickup,
                'selesai' => $completed,
            ],
            'payments' => [
                'production_verified_revenue' => $prodRevenue,
                'production_verified_count' => $prodCount,
                'sandbox_settled_revenue' => $sandboxRevenue,
                'sandbox_settled_count' => $sandboxCount,
            ],
            'recent_inventory_activities' => $recentInventory,
        ];
    }

    /**
     * Dashboard bisnis Super Admin (memisahkan metrik lifetime & metrik periode terpilih, serta isolasi Sandbox vs Production).
     */
    public function superAdminDashboard(
        string $period = 'month',
        string $environment = 'sandbox',
        ?string $startDate = null,
        ?string $endDate = null
    ): array {
        $env = $this->normalizeEnvironment($environment);
        $range = $this->resolvePeriod($period, $startDate, $endDate);

        // Lifetime entity counts
        $totalCustomers = User::where('role', 'customer')->count();
        $activeStoreAdmins = User::where('role', 'admin')->where('is_active', true)->count();
        $totalStoreAdmins = User::where('role', 'admin')->count();
        $activeProducts = Product::where('is_available', true)->count();
        $totalVariants = ProductVariant::count();

        // Period metrics (dibatasi [start_utc, end_utc))
        $periodOrdersBase = Order::where('order_date', '>=', $range['start_utc'])
            ->where('order_date', '<', $range['end_utc']);

        $totalOrdersInPeriod = (clone $periodOrdersBase)->count();
        $completedOrdersInPeriod = Order::where('order_status', Order::STATUS_COMPLETED)
            ->where('picked_up_at', '>=', $range['start_utc'])
            ->where('picked_up_at', '<', $range['end_utc'])
            ->count();

        // Verified payments per environment (berdasarkan settled_at/paid_at)
        $sandboxSettled = $this->aggregateSettledPayments('sandbox', $range['start_utc'], $range['end_utc']);
        $productionSettled = $this->aggregateSettledPayments('production', $range['start_utc'], $range['end_utc']);

        $selectedSettled = $env === 'production' ? $productionSettled : $sandboxSettled;
        $prevSelectedSettled = $this->aggregateSettledPayments($env, $range['prev_start_utc'], $range['prev_end_utc']);

        $reconciliationCount = Payment::where('reconciliation_status', Payment::RECONCILE_REQUIRED)->count();
        $legacyUnverifiedCount = Order::where('payment_status', Order::PAYMENT_PAID)
            ->whereDoesntHave('payments', fn ($q) => $q->where('attempt_status', Payment::ATTEMPT_SETTLED))
            ->count();

        $growthPercent = null;
        if ($prevSelectedSettled['gross_sales'] > 0) {
            $growthPercent = round(
                (($selectedSettled['gross_sales'] - $prevSelectedSettled['gross_sales']) / $prevSelectedSettled['gross_sales']) * 100,
                2
            );
        }

        return [
            'environment' => $env,
            'is_sandbox' => $env === 'sandbox',
            'period' => [
                'key' => $range['period'],
                'timezone' => $range['timezone'],
                'start_date' => $range['start_wib'],
                'end_date' => $range['end_wib'],
            ],
            'lifetime_metrics' => [
                'total_customers' => $totalCustomers,
                'active_store_admins' => $activeStoreAdmins,
                'total_store_admins' => $totalStoreAdmins,
                'active_products' => $activeProducts,
                'total_variants' => $totalVariants,
                'reconciliation_required_count' => $reconciliationCount,
                'legacy_unverified_orders_count' => $legacyUnverifiedCount,
            ],
            'period_metrics' => [
                'total_orders' => $totalOrdersInPeriod,
                'completed_orders' => $completedOrdersInPeriod,
                'verified_payments_count' => $selectedSettled['count'],
                'selected_environment_gross_sales' => $selectedSettled['gross_sales'],
                'previous_period_gross_sales' => $prevSelectedSettled['gross_sales'],
                'sales_growth_percent' => $growthPercent,
                'sandbox_sales_total' => $sandboxSettled['gross_sales'],
                'sandbox_verified_count' => $sandboxSettled['count'],
                'production_verified_revenue' => $productionSettled['gross_sales'],
                'production_verified_count' => $productionSettled['count'],
            ],
            'financial_notes' => 'Gross sales berasal dari pembayaran Midtrans terverifikasi (settlement) pada environment terpilih. Gross sales bukan laba bersih karena biaya operasional, MDR gateway, dan pajak tidak dihitung di sistem ini.',
        ];
    }

    /**
     * Laporan penjualan lengkap (ringkasan, tren chart harian/mingguan/bulanan, distribusi status, kategori).
     */
    public function salesReport(
        string $period = 'month',
        string $environment = 'sandbox',
        ?string $startDate = null,
        ?string $endDate = null,
        ?string $grouping = null
    ): array {
        $env = $this->normalizeEnvironment($environment);
        $range = $this->resolvePeriod($period, $startDate, $endDate, $grouping);

        $settledPayments = Payment::where('attempt_status', Payment::ATTEMPT_SETTLED)
            ->where('payment_status', Order::PAYMENT_PAID)
            ->where('gateway_environment', $env)
            ->whereRaw('COALESCE(settled_at, paid_at) >= ?', [$range['start_utc']])
            ->whereRaw('COALESCE(settled_at, paid_at) < ?', [$range['end_utc']])
            ->get(['id_payment', 'id_order', 'amount_to_pay', 'settled_at', 'paid_at']);

        $grossSales = (int) $settledPayments->sum('amount_to_pay');
        $verifiedCount = $settledPayments->count();

        $refundTotal = (int) Payment::where('gateway_environment', $env)
            ->where(function ($q) {
                $q->where('attempt_status', Payment::ATTEMPT_REFUND_REVIEW)
                    ->orWhereIn('gateway_status', ['refund', 'partial_refund']);
            })
            ->whereRaw('COALESCE(settled_at, paid_at, updated_at) >= ?', [$range['start_utc']])
            ->whereRaw('COALESCE(settled_at, paid_at, updated_at) < ?', [$range['end_utc']])
            ->sum('amount_to_pay');

        $reconciliationCount = Payment::where('gateway_environment', $env)
            ->where('reconciliation_status', Payment::RECONCILE_REQUIRED)
            ->count();

        // Filter order untuk environment terpilih (berdasarkan relasi payments pada environment tersebut)
        $envOrdersQuery = Order::where('order_date', '>=', $range['start_utc'])
            ->where('order_date', '<', $range['end_utc'])
            ->whereHas('payments', fn ($pq) => $pq->where('gateway_environment', $env));

        $totalOrderValue = (int) (clone $envOrdersQuery)->sum('grand_total');
        $cancelledCount = (clone $envOrdersQuery)->where('order_status', Order::STATUS_CANCELLED)->count();
        $expiredCount = (clone $envOrdersQuery)->where('order_status', Order::STATUS_EXPIRED)->count();
        $pendingCount = (clone $envOrdersQuery)->where('order_status', Order::STATUS_PENDING_PAYMENT)->count();
        $completedCount = (clone $envOrdersQuery)->where('order_status', Order::STATUS_COMPLETED)->count();

        // Distribusi status pesanan
        $statusRows = (clone $envOrdersQuery)
            ->select('order_status', DB::raw('COUNT(*) as total'))
            ->groupBy('order_status')
            ->pluck('total', 'order_status')
            ->all();

        // Time-series chart (dikelompokkan berdasarkan zona waktu WIB)
        $buckets = [];
        foreach ($settledPayments as $pay) {
            $ts = ($pay->settled_at ?? $pay->paid_at)?->copy()->setTimezone(self::BUSINESS_TZ);
            if (!$ts) {
                continue;
            }
            $bucketKey = match ($range['grouping']) {
                'monthly' => $ts->format('Y-m'),
                'weekly' => $ts->copy()->startOfWeek()->format('Y-m-d'),
                default => $ts->format('Y-m-d'),
            };
            if (!isset($buckets[$bucketKey])) {
                $buckets[$bucketKey] = [
                    'label' => $bucketKey,
                    'gross_sales' => 0,
                    'transactions' => 0,
                ];
            }
            $buckets[$bucketKey]['gross_sales'] += (int) $pay->amount_to_pay;
            $buckets[$bucketKey]['transactions'] += 1;
        }
        ksort($buckets);

        // Penjualan per kategori dari order_items yang terkait payment settled pada environment & periode ini
        $settledOrderIds = $settledPayments->pluck('id_order')->unique()->values()->all();
        $categorySales = [];
        if (!empty($settledOrderIds)) {
            $categorySales = DB::table('order_items as oi')
                ->leftJoin('products as p', 'p.id_product', '=', 'oi.id_product')
                ->leftJoin('categories as c', 'c.id_category', '=', 'p.id_category')
                ->whereIn('oi.id_order', $settledOrderIds)
                ->selectRaw("COALESCE(c.category_name, 'Lainnya') as category_name")
                ->selectRaw('SUM(oi.quantity) as qty_sold')
                ->selectRaw('SUM(COALESCE(oi.line_total, oi.price_at_purchase * oi.quantity)) as sales_total')
                ->groupByRaw("COALESCE(c.category_name, 'Lainnya')")
                ->orderByDesc('sales_total')
                ->get()
                ->map(fn ($row) => [
                    'category_name' => (string) $row->category_name,
                    'qty_sold' => (int) $row->qty_sold,
                    'sales_total' => (int) $row->sales_total,
                ])
                ->all();
        }

        $prevSettled = $this->aggregateSettledPayments($env, $range['prev_start_utc'], $range['prev_end_utc']);
        $growthPercent = $prevSettled['gross_sales'] > 0
            ? round((($grossSales - $prevSettled['gross_sales']) / $prevSettled['gross_sales']) * 100, 2)
            : null;

        return [
            'environment' => $env,
            'is_sandbox' => $env === 'sandbox',
            'period' => [
                'key' => $range['period'],
                'timezone' => $range['timezone'],
                'start_date' => $range['start_wib'],
                'end_date' => $range['end_wib'],
                'grouping' => $range['grouping'],
            ],
            'summary' => [
                'total_order_value' => $totalOrderValue,
                'gross_sales' => $grossSales,
                'verified_refunds' => $refundTotal,
                'net_sales_after_refund' => max(0, $grossSales - $refundTotal),
                'verified_transactions_count' => $verifiedCount,
                'completed_orders_count' => $completedCount,
                'pending_orders_count' => $pendingCount,
                'cancelled_orders_count' => $cancelledCount,
                'expired_orders_count' => $expiredCount,
                'reconciliation_required_count' => $reconciliationCount,
                'previous_period_gross_sales' => $prevSettled['gross_sales'],
                'sales_growth_percent' => $growthPercent,
            ],
            'chart_series' => array_values($buckets),
            'status_distribution' => $statusRows,
            'category_sales' => $categorySales,
            'generated_at_wib' => Carbon::now(self::BUSINESS_TZ)->format('Y-m-d H:i:s') . ' WIB',
        ];
    }

    /**
     * Daftar transaksi terfilter (mendukung pagination atau full dataset untuk ekspor CSV/PDF).
     */
    public function queryTransactions(
        string $period = 'month',
        string $environment = 'sandbox',
        ?string $startDate = null,
        ?string $endDate = null,
        ?string $orderStatus = null,
        ?string $paymentStatus = null,
        int $perPage = 20,
        bool $paginate = true
    ): array {
        $env = $this->normalizeEnvironment($environment);
        $range = $this->resolvePeriod($period, $startDate, $endDate);

        $query = Order::with(['user:id_user,full_name,email', 'payment'])
            ->where('order_date', '>=', $range['start_utc'])
            ->where('order_date', '<', $range['end_utc'])
            ->whereHas('payments', fn ($pq) => $pq->where('gateway_environment', $env))
            ->orderByDesc('id_order');

        if ($orderStatus !== null && $orderStatus !== '') {
            $query->where('order_status', $orderStatus);
        }
        if ($paymentStatus !== null && $paymentStatus !== '') {
            $query->where('payment_status', $paymentStatus);
        }

        $mapper = function (Order $o) use ($env) {
            $p = $o->payment;
            $settledWib = ($p?->settled_at ?? $p?->paid_at)?->copy()->setTimezone(self::BUSINESS_TZ)->format('Y-m-d H:i') ?? '-';
            $orderWib = $o->order_date?->copy()->setTimezone(self::BUSINESS_TZ)->format('Y-m-d H:i') ?? '-';

            return [
                'id_order' => (int) $o->id_order,
                'invoice_number' => (string) $o->invoice_number,
                'customer_name' => (string) ($o->user?->full_name ?? '-'),
                'order_date_wib' => $orderWib,
                'settled_at_wib' => $settledWib,
                'order_status' => (string) $o->order_status,
                'payment_status' => (string) $o->payment_status,
                'gateway_environment' => (string) ($p?->gateway_environment ?? $env),
                'grand_total' => (int) $o->grand_total,
                'verified_paid_amount' => ($p && $p->attempt_status === Payment::ATTEMPT_SETTLED && $p->payment_status === Order::PAYMENT_PAID)
                    ? (int) $p->amount_to_pay
                    : 0,
            ];
        };

        if (!$paginate) {
            $items = $query->limit(5000)->get()->map($mapper)->values()->all();
            return [
                'environment' => $env,
                'period' => $range,
                'data' => $items,
            ];
        }

        $paged = $query->paginate(min(50, max(1, $perPage)));
        return [
            'environment' => $env,
            'period' => [
                'key' => $range['period'],
                'timezone' => $range['timezone'],
                'start_date' => $range['start_wib'],
                'end_date' => $range['end_wib'],
            ],
            'data' => $paged->getCollection()->map($mapper)->values()->all(),
            'meta' => [
                'current_page' => $paged->currentPage(),
                'last_page' => $paged->lastPage(),
                'per_page' => $paged->perPage(),
                'total' => $paged->total(),
            ],
        ];
    }

    /**
     * Produk terlaris murni dari order_items milik pembayaran terverifikasi (settlement) pada environment & periode terpilih.
     * Menggunakan snapshot nama & harga transaksi; produk yang sudah nonaktif tetap terhitung dalam riwayat penjualan.
     */
    public function bestSellingProducts(
        string $period = 'month',
        string $environment = 'sandbox',
        ?string $startDate = null,
        ?string $endDate = null,
        int $limit = 10
    ): array {
        $env = $this->normalizeEnvironment($environment);
        $range = $this->resolvePeriod($period, $startDate, $endDate);

        $settledOrderIds = Payment::where('attempt_status', Payment::ATTEMPT_SETTLED)
            ->where('payment_status', Order::PAYMENT_PAID)
            ->where('gateway_environment', $env)
            ->whereRaw('COALESCE(settled_at, paid_at) >= ?', [$range['start_utc']])
            ->whereRaw('COALESCE(settled_at, paid_at) < ?', [$range['end_utc']])
            ->pluck('id_order')
            ->unique()
            ->values()
            ->all();

        $rows = [];
        if (!empty($settledOrderIds)) {
            $rows = DB::table('order_items as oi')
                ->leftJoin('products as p', 'p.id_product', '=', 'oi.id_product')
                ->leftJoin('categories as c', 'c.id_category', '=', 'p.id_category')
                ->whereIn('oi.id_order', $settledOrderIds)
                ->selectRaw('oi.id_product')
                ->selectRaw("MAX(COALESCE(NULLIF(oi.product_name_snapshot, ''), p.product_name, 'Produk')) as product_name")
                ->selectRaw("MAX(COALESCE(c.category_name, 'Lainnya')) as category_name")
                ->selectRaw('MAX(COALESCE(p.is_available, 0)) as is_active')
                ->selectRaw('SUM(oi.quantity) as total_qty')
                ->selectRaw('SUM(COALESCE(oi.line_total, oi.price_at_purchase * oi.quantity)) as total_sales')
                ->groupBy('oi.id_product')
                ->orderByDesc('total_qty')
                ->orderByDesc('total_sales')
                ->limit(min(50, max(1, $limit)))
                ->get()
                ->map(fn ($r) => [
                    'id_product' => (int) $r->id_product,
                    'product_name' => (string) $r->product_name,
                    'category_name' => (string) $r->category_name,
                    'is_active' => (bool) $r->is_active,
                    'qty_sold' => (int) $r->total_qty,
                    'sales_total' => (int) $r->total_sales,
                ])
                ->all();
        }

        return [
            'environment' => $env,
            'is_sandbox' => $env === 'sandbox',
            'period' => [
                'key' => $range['period'],
                'timezone' => $range['timezone'],
                'start_date' => $range['start_wib'],
                'end_date' => $range['end_wib'],
            ],
            'data' => $rows,
            'notes' => 'Dihitung eksklusif dari transaksi settlement terverifikasi; mengecualikan pesanan pending, dibatalkan, kedaluwarsa, keranjang, dan wishlist.',
        ];
    }

    /**
     * Laporan snapshot inventori saat ini (read-only, tidak pernah mengubah stok).
     */
    public function inventoryReport(?int $customThreshold = null): array
    {
        $threshold = $customThreshold !== null && $customThreshold > 0
            ? min(1000, $customThreshold)
            : $this->storeSettingsService->lowStockThreshold();

        $variants = ProductVariant::with('product.category')
            ->orderByRaw('(stock - reserved_stock) ASC')
            ->orderBy('id_variant', 'asc')
            ->get();

        $items = [];
        $outOfStockCount = 0;
        $lowStockCount = 0;
        $totalPhysical = 0;
        $totalReserved = 0;

        foreach ($variants as $v) {
            $physical = (int) $v->stock;
            $reserved = (int) $v->reserved_stock;
            $available = max(0, $physical - $reserved);
            $totalPhysical += $physical;
            $totalReserved += $reserved;

            if ($available === 0) {
                $outOfStockCount++;
            }
            if ($available <= $threshold) {
                $lowStockCount++;
            }

            $items[] = [
                'id_variant' => (int) $v->id_variant,
                'id_product' => (int) $v->id_product,
                'product_name' => (string) ($v->product?->product_name ?? 'Produk'),
                'category_name' => (string) ($v->product?->category?->category_name ?? 'Lainnya'),
                'sku' => (string) ($v->sku ?? ''),
                'color' => (string) $v->color,
                'size' => (string) $v->size,
                'physical_stock' => $physical,
                'reserved_stock' => $reserved,
                'available_stock' => $available,
                'is_active' => (bool) ($v->is_active && ($v->product?->is_available ?? false)),
                'is_low_stock' => $available <= $threshold,
                'is_out_of_stock' => $available === 0,
            ];
        }

        return [
            'snapshot_type' => 'current_live_inventory',
            'generated_at_wib' => Carbon::now(self::BUSINESS_TZ)->format('Y-m-d H:i:s') . ' WIB',
            'low_stock_threshold' => $threshold,
            'summary' => [
                'total_variants' => count($items),
                'total_physical_stock' => $totalPhysical,
                'total_reserved_stock' => $totalReserved,
                'total_available_stock' => max(0, $totalPhysical - $totalReserved),
                'low_stock_variants_count' => $lowStockCount,
                'out_of_stock_variants_count' => $outOfStockCount,
            ],
            'data' => $items,
        ];
    }

    private function aggregateSettledPayments(string $env, Carbon $startUtc, Carbon $endUtc): array
    {
        $row = Payment::where('attempt_status', Payment::ATTEMPT_SETTLED)
            ->where('payment_status', Order::PAYMENT_PAID)
            ->where('gateway_environment', $env)
            ->whereRaw('COALESCE(settled_at, paid_at) >= ?', [$startUtc])
            ->whereRaw('COALESCE(settled_at, paid_at) < ?', [$endUtc])
            ->selectRaw('COUNT(*) as tx_count, COALESCE(SUM(amount_to_pay), 0) as gross_sales')
            ->first();

        return [
            'count' => (int) ($row->tx_count ?? 0),
            'gross_sales' => (int) ($row->gross_sales ?? 0),
        ];
    }

    public function normalizeEnvironment(?string $environment): string
    {
        return strtolower(trim((string) $environment)) === 'production'
            ? 'production'
            : 'sandbox';
    }
}
