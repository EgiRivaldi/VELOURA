<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\AdminAuditLog;
use App\Services\Analytics\SalesAnalyticsService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Validator;

class SuperAdminDashboardController extends Controller
{
    public function __construct(
        private readonly SalesAnalyticsService $analyticsService,
    ) {
    }

    public function show(Request $request): JsonResponse
    {
        $validator = Validator::make($request->query(), [
            'period' => 'nullable|string|in:today,7d,month,year,custom',
            'environment' => 'nullable|string|in:sandbox,production',
            'start_date' => 'nullable|date_format:Y-m-d',
            'end_date' => 'nullable|date_format:Y-m-d',
        ]);

        if ($validator->fails()) {
            return response()->json([
                'success' => false,
                'message' => 'Parameter filter dashboard Super Admin tidak valid.',
                'errors' => $validator->errors(),
            ], 422);
        }

        try {
            $data = $this->analyticsService->superAdminDashboard(
                period: (string) $request->input('period', 'month'),
                environment: (string) $request->input('environment', 'sandbox'),
                startDate: $request->input('start_date'),
                endDate: $request->input('end_date')
            );

            return response()->json([
                'success' => true,
                'message' => 'Dashboard bisnis Super Admin berhasil dimuat.',
                'data' => $data,
            ]);
        } catch (\InvalidArgumentException $e) {
            return response()->json([
                'success' => false,
                'message' => $e->getMessage(),
            ], 422);
        }
    }

    public function auditLogs(Request $request): JsonResponse
    {
        $perPage = min(50, max(1, (int) $request->input('per_page', 20)));
        $logs = AdminAuditLog::with('actor:id_user,full_name,email,role')
            ->orderByDesc('id_audit_log')
            ->paginate($perPage);

        return response()->json([
            'success' => true,
            'message' => 'Log audit administratif berhasil dimuat.',
            'data' => $logs->getCollection()->map(fn (AdminAuditLog $log) => [
                'id_audit_log' => (int) $log->id_audit_log,
                'actor_id' => (int) $log->actor_id,
                'actor_name' => (string) ($log->actor?->full_name ?? 'Super Admin'),
                'actor_role' => (string) $log->actor_role,
                'action' => (string) $log->action,
                'target_type' => (string) $log->target_type,
                'target_id' => $log->target_id,
                'summary' => (string) $log->summary,
                'changes' => $log->changes_json ?? [],
                'created_at' => $log->created_at?->copy()->utc()->toIso8601String(),
            ])->values(),
            'meta' => [
                'current_page' => $logs->currentPage(),
                'last_page' => $logs->lastPage(),
                'per_page' => $logs->perPage(),
                'total' => $logs->total(),
            ],
        ]);
    }
}
