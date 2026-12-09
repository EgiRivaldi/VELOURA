<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Resources\Api\V1\NotificationResource;
use App\Models\Notification;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class NotificationController extends Controller
{
    private const DEFAULT_PER_PAGE = 30;
    private const MAX_PER_PAGE = 50;

    public function index(Request $request): JsonResponse
    {
        $user = $request->user();
        $perPage = min(self::MAX_PER_PAGE, max(1, (int) $request->input('per_page', self::DEFAULT_PER_PAGE)));

        $notifications = Notification::select([
            'id_notification',
            'id_user',
            'type',
            'related_order_id',
            'title',
            'message',
            'is_read',
            'read_at',
            'created_at',
        ])
            ->where('id_user', $user->id_user)
            ->orderByDesc('id_notification')
            ->paginate($perPage);

        $unreadCount = Notification::where('id_user', $user->id_user)
            ->where('is_read', false)
            ->count();

        return response()->json([
            'success' => true,
            'message' => 'Daftar notifikasi berhasil dimuat.',
            'data' => $notifications->getCollection()
                ->map(fn (Notification $n) => (new NotificationResource($n))->resolve($request))
                ->values(),
            'unread_count' => $unreadCount,
            'meta' => [
                'current_page' => $notifications->currentPage(),
                'last_page' => $notifications->lastPage(),
                'per_page' => $notifications->perPage(),
                'total' => $notifications->total(),
            ],
        ]);
    }

    public function unreadCount(Request $request): JsonResponse
    {
        $user = $request->user();
        $count = Notification::where('id_user', $user->id_user)
            ->where('is_read', false)
            ->count();

        return response()->json([
            'success' => true,
            'data' => [
                'unread_count' => $count,
            ],
        ]);
    }

    public function markRead(Request $request, $id): JsonResponse
    {
        if (!ctype_digit((string) $id)) {
            return response()->json([
                'success' => false,
                'message' => 'Notifikasi tidak ditemukan.',
            ], 404);
        }

        $user = $request->user();
        $notification = Notification::find((int) $id);
        if (!$notification) {
            return response()->json([
                'success' => false,
                'message' => 'Notifikasi tidak ditemukan.',
            ], 404);
        }

        if ((int) $notification->id_user !== (int) $user->id_user) {
            return response()->json([
                'success' => false,
                'error_code' => 'forbidden_notification_access',
                'message' => 'Anda tidak memiliki izin mengakses notifikasi milik akun lain.',
            ], 403);
        }

        if (!$notification->is_read) {
            $notification->update([
                'is_read' => true,
                'read_at' => now(),
            ]);
        }

        return response()->json([
            'success' => true,
            'message' => 'Notifikasi ditandai sudah dibaca.',
            'data' => (new NotificationResource($notification->fresh()))->resolve($request),
        ]);
    }

    public function markAllRead(Request $request): JsonResponse
    {
        $user = $request->user();
        $updated = Notification::where('id_user', $user->id_user)
            ->where('is_read', false)
            ->update([
                'is_read' => true,
                'read_at' => now(),
            ]);

        return response()->json([
            'success' => true,
            'message' => 'Seluruh notifikasi ditandai sudah dibaca.',
            'data' => [
                'updated_count' => $updated,
                'unread_count' => 0,
            ],
        ]);
    }
}
