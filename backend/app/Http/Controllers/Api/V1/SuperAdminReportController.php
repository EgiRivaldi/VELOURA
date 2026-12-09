<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Services\Admin\AdminAuditService;
use App\Services\Analytics\ReportExportService;
use App\Services\Analytics\SalesAnalyticsService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Response;
use Illuminate\Support\Facades\Validator;

class SuperAdminReportController extends Controller
{
    public function __construct(
        private readonly SalesAnalyticsService $analyticsService,
        private readonly ReportExportService $exportService,
        private readonly AdminAuditService $auditService,
    ) {
    }

    public function sales(Request $request): JsonResponse
    {
        $validation = $this->validateReportFilters($request);
        if ($validation !== null) {
            return $validation;
        }

        try {
            $data = $this->analyticsService->salesReport(
                period: (string) $request->input('period', 'month'),
                environment: (string) $request->input('environment', 'sandbox'),
                startDate: $request->input('start_date'),
                endDate: $request->input('end_date'),
                grouping: $request->input('grouping')
            );

            return response()->json([
                'success' => true,
                'message' => 'Laporan penjualan berhasil dimuat.',
                'data' => $data,
            ]);
        } catch (\InvalidArgumentException $e) {
            return response()->json(['success' => false, 'message' => $e->getMessage()], 422);
        }
    }

    public function transactions(Request $request): JsonResponse
    {
        $validation = $this->validateReportFilters($request, true);
        if ($validation !== null) {
            return $validation;
        }

        try {
            $result = $this->analyticsService->queryTransactions(
                period: (string) $request->input('period', 'month'),
                environment: (string) $request->input('environment', 'sandbox'),
                startDate: $request->input('start_date'),
                endDate: $request->input('end_date'),
                orderStatus: $request->input('order_status'),
                paymentStatus: $request->input('payment_status'),
                perPage: (int) $request->input('per_page', 20),
                paginate: true
            );

            return response()->json([
                'success' => true,
                'message' => 'Daftar transaksi laporan berhasil dimuat.',
                'environment' => $result['environment'],
                'period' => $result['period'],
                'data' => $result['data'],
                'meta' => $result['meta'],
            ]);
        } catch (\InvalidArgumentException $e) {
            return response()->json(['success' => false, 'message' => $e->getMessage()], 422);
        }
    }

    public function bestSellingProducts(Request $request): JsonResponse
    {
        $validation = $this->validateReportFilters($request);
        if ($validation !== null) {
            return $validation;
        }

        try {
            $result = $this->analyticsService->bestSellingProducts(
                period: (string) $request->input('period', 'month'),
                environment: (string) $request->input('environment', 'sandbox'),
                startDate: $request->input('start_date'),
                endDate: $request->input('end_date'),
                limit: (int) $request->input('limit', 10)
            );

            return response()->json([
                'success' => true,
                'message' => 'Laporan produk terlaris berhasil dimuat.',
                'data' => $result,
            ]);
        } catch (\InvalidArgumentException $e) {
            return response()->json(['success' => false, 'message' => $e->getMessage()], 422);
        }
    }

    public function inventory(Request $request): JsonResponse
    {
        $validator = Validator::make($request->query(), [
            'low_stock_threshold' => 'nullable|integer|min:1|max:1000',
        ]);
        if ($validator->fails()) {
            return response()->json([
                'success' => false,
                'message' => 'Parameter threshold stok rendah tidak valid.',
                'errors' => $validator->errors(),
            ], 422);
        }

        $threshold = $request->filled('low_stock_threshold')
            ? (int) $request->input('low_stock_threshold')
            : null;

        return response()->json([
            'success' => true,
            'message' => 'Laporan snapshot inventori berhasil dimuat.',
            'data' => $this->analyticsService->inventoryReport($threshold),
        ]);
    }

    public function export(Request $request): Response|JsonResponse
    {
        $validator = Validator::make($request->query(), [
            'format' => 'required|string|in:csv,pdf',
            'period' => 'nullable|string|in:today,7d,month,year,custom',
            'environment' => 'nullable|string|in:sandbox,production',
            'start_date' => 'nullable|date_format:Y-m-d',
            'end_date' => 'nullable|date_format:Y-m-d',
            'order_status' => 'nullable|string|in:menunggu_pembayaran,dibayar,diproses,siap_diambil,selesai,dibatalkan,kedaluwarsa',
            'payment_status' => 'nullable|string|in:unpaid,pending,paid,cancelled,expired',
        ]);

        if ($validator->fails()) {
            return response()->json([
                'success' => false,
                'message' => 'Parameter ekspor laporan tidak valid.',
                'errors' => $validator->errors(),
            ], 422);
        }

        $format = strtolower((string) $request->input('format', 'csv'));
        $period = (string) $request->input('period', 'month');
        $env = $this->analyticsService->normalizeEnvironment($request->input('environment', 'sandbox'));

        try {
            $sales = $this->analyticsService->salesReport(
                period: $period,
                environment: $env,
                startDate: $request->input('start_date'),
                endDate: $request->input('end_date')
            );

            $tx = $this->analyticsService->queryTransactions(
                period: $period,
                environment: $env,
                startDate: $request->input('start_date'),
                endDate: $request->input('end_date'),
                orderStatus: $request->input('order_status'),
                paymentStatus: $request->input('payment_status'),
                paginate: false
            );
        } catch (\InvalidArgumentException $e) {
            return response()->json(['success' => false, 'message' => $e->getMessage()], 422);
        }

        $startLabel = (string) ($sales['period']['start_date'] ?? date('Y-m-d'));
        $endLabel = (string) ($sales['period']['end_date'] ?? date('Y-m-d'));
        $filename = "veloura_sales_{$env}_{$startLabel}_to_{$endLabel}.{$format}";

        $this->auditService->record(
            actor: $request->user(),
            action: "report.exported_{$format}",
            targetType: 'sales_report',
            targetId: "{$env}:{$startLabel}:{$endLabel}",
            summary: "Ekspor laporan penjualan ({$format}, {$env}, {$startLabel} s/d {$endLabel}).",
            changes: [
                'format' => $format,
                'environment' => $env,
                'period' => $period,
                'rows' => count($tx['data']),
            ],
            ipAddress: $request->ip()
        );

        if ($format === 'pdf') {
            $pdfBytes = $this->exportService->buildPdf($sales, $tx['data']);
            return response($pdfBytes, 200, [
                'Content-Type' => 'application/pdf',
                'Content-Disposition' => 'attachment; filename="' . $filename . '"',
                'X-Content-Type-Options' => 'nosniff',
                'Cache-Control' => 'private, no-store',
            ]);
        }

        $csvBytes = $this->exportService->buildCsv($sales, $tx['data']);
        return response($csvBytes, 200, [
            'Content-Type' => 'text/csv; charset=UTF-8',
            'Content-Disposition' => 'attachment; filename="' . $filename . '"',
            'X-Content-Type-Options' => 'nosniff',
            'Cache-Control' => 'private, no-store',
        ]);
    }

    private function validateReportFilters(Request $request, bool $includeStatusFilters = false): ?JsonResponse
    {
        $rules = [
            'period' => 'nullable|string|in:today,7d,month,year,custom',
            'environment' => 'nullable|string|in:sandbox,production',
            'start_date' => 'nullable|date_format:Y-m-d',
            'end_date' => 'nullable|date_format:Y-m-d',
            'grouping' => 'nullable|string|in:daily,weekly,monthly',
            'limit' => 'nullable|integer|min:1|max:50',
        ];
        if ($includeStatusFilters) {
            $rules['order_status'] = 'nullable|string|in:menunggu_pembayaran,dibayar,diproses,siap_diambil,selesai,dibatalkan,kedaluwarsa';
            $rules['payment_status'] = 'nullable|string|in:unpaid,pending,paid,cancelled,expired';
            $rules['per_page'] = 'nullable|integer|min:1|max:50';
            $rules['page'] = 'nullable|integer|min:1';
        }

        $validator = Validator::make($request->query(), $rules);
        if ($validator->fails()) {
            return response()->json([
                'success' => false,
                'message' => 'Parameter filter laporan tidak valid.',
                'errors' => $validator->errors(),
            ], 422);
        }
        return null;
    }
}
