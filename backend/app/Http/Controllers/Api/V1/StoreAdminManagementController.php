<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\User;
use App\Services\Admin\AdminAuditService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Validator;
use Illuminate\Validation\Rules\Password;

/**
 * Pengelolaan akun Admin Toko khusus Super Admin.
 * - Role akun baru dipaksa menjadi `admin` oleh server (menolak privilege escalation).
 * - Tidak mengizinkan modifikasi akun `super_admin` atau `customer` melalui endpoint ini.
 * - Deaktivasi langsung mencabut seluruh token Sanctum dan sesi aktif.
 */
class StoreAdminManagementController extends Controller
{
    public function __construct(
        private readonly AdminAuditService $auditService,
    ) {
    }

    public function index(Request $request): JsonResponse
    {
        $query = User::where('role', 'admin')->orderByDesc('id_user');

        if ($request->filled('search')) {
            $kw = trim((string) $request->input('search'));
            $query->where(function ($q) use ($kw) {
                $q->where('full_name', 'like', "%{$kw}%")
                    ->orWhere('email', 'like', "%{$kw}%")
                    ->orWhere('phone_number', 'like', "%{$kw}%");
            });
        }

        if ($request->filled('status')) {
            $status = strtolower(trim((string) $request->input('status')));
            if ($status === 'active') {
                $query->where('is_active', true);
            } elseif ($status === 'inactive') {
                $query->where('is_active', false);
            }
        }

        $admins = $query->get()->map(fn (User $u) => $this->serializeAdmin($u))->values();

        return response()->json([
            'success' => true,
            'message' => 'Daftar Admin Toko berhasil dimuat.',
            'data' => $admins,
            'summary' => [
                'total' => User::where('role', 'admin')->count(),
                'active' => User::where('role', 'admin')->where('is_active', true)->count(),
                'inactive' => User::where('role', 'admin')->where('is_active', false)->count(),
            ],
        ]);
    }

    public function show($id): JsonResponse
    {
        $admin = $this->findStoreAdmin($id);
        if (!$admin) {
            return response()->json([
                'success' => false,
                'message' => 'Akun Admin Toko tidak ditemukan.',
            ], 404);
        }

        return response()->json([
            'success' => true,
            'data' => $this->serializeAdmin($admin),
        ]);
    }

    public function store(Request $request): JsonResponse
    {
        // Tolak percobaan menyuntikkan role selain admin
        if ($request->filled('role') && strtolower(trim((string) $request->input('role'))) !== 'admin') {
            return response()->json([
                'success' => false,
                'error_code' => 'privilege_escalation_blocked',
                'message' => 'Endpoint ini hanya dapat membuat akun dengan role Admin Toko.',
            ], 403);
        }

        $validator = Validator::make($request->all(), [
            'full_name' => 'required|string|min:2|max:120',
            'email' => 'required|email:rfc|max:150|unique:users,email',
            'phone_number' => 'nullable|string|max:30',
            'password' => ['required', 'string', 'confirmed', Password::min(8)->letters()->numbers()],
        ]);

        if ($validator->fails()) {
            return response()->json([
                'success' => false,
                'message' => 'Validasi pembuatan akun Admin Toko gagal.',
                'errors' => $validator->errors(),
            ], 422);
        }

        $email = strtolower(trim((string) $request->input('email')));
        $actor = $request->user();

        $admin = User::create([
            'full_name' => trim((string) $request->input('full_name')),
            'email' => $email,
            'phone_number' => $request->filled('phone_number') ? trim((string) $request->input('phone_number')) : null,
            'password' => Hash::make((string) $request->input('password')),
            'role' => 'admin', // Dipaksa di server
            'is_active' => true,
            'must_change_password' => true,
            'auth_provider' => 'local',
            'created_by' => (int) $actor->id_user,
            'created_at' => now(),
        ]);

        $this->auditService->record(
            actor: $actor,
            action: 'store_admin.created',
            targetType: 'user',
            targetId: $admin->id_user,
            summary: "Akun Admin Toko '{$admin->full_name}' ({$admin->email}) dibuat.",
            changes: ['email' => $admin->email, 'role' => 'admin', 'is_active' => true],
            ipAddress: $request->ip()
        );

        return response()->json([
            'success' => true,
            'message' => 'Akun Admin Toko berhasil dibuat.',
            'data' => $this->serializeAdmin($admin),
        ], 201);
    }

    public function update(Request $request, $id): JsonResponse
    {
        $admin = $this->findStoreAdmin($id);
        if (!$admin) {
            return response()->json([
                'success' => false,
                'message' => 'Akun Admin Toko tidak ditemukan atau bukan role Admin Toko.',
            ], 404);
        }

        if ($request->filled('role') && strtolower(trim((string) $request->input('role'))) !== 'admin') {
            return response()->json([
                'success' => false,
                'error_code' => 'privilege_escalation_blocked',
                'message' => 'Perubahan role tidak diizinkan melalui pengelolaan Admin Toko.',
            ], 403);
        }

        $validator = Validator::make($request->all(), [
            'full_name' => 'sometimes|required|string|min:2|max:120',
            'email' => 'sometimes|required|email:rfc|max:150|unique:users,email,' . $admin->id_user . ',id_user',
            'phone_number' => 'nullable|string|max:30',
        ]);

        if ($validator->fails()) {
            return response()->json([
                'success' => false,
                'message' => 'Validasi pembaruan profil Admin Toko gagal.',
                'errors' => $validator->errors(),
            ], 422);
        }

        $before = $admin->only(['full_name', 'email', 'phone_number']);
        $updates = [];
        if ($request->has('full_name')) {
            $updates['full_name'] = trim((string) $request->input('full_name'));
        }
        if ($request->has('email')) {
            $updates['email'] = strtolower(trim((string) $request->input('email')));
        }
        if ($request->has('phone_number')) {
            $updates['phone_number'] = $request->filled('phone_number')
                ? trim((string) $request->input('phone_number'))
                : null;
        }

        if (!empty($updates)) {
            $admin->update($updates);
        }

        $this->auditService->record(
            actor: $request->user(),
            action: 'store_admin.updated',
            targetType: 'user',
            targetId: $admin->id_user,
            summary: "Profil Admin Toko '{$admin->full_name}' diperbarui.",
            changes: ['before' => $before, 'after' => $updates],
            ipAddress: $request->ip()
        );

        return response()->json([
            'success' => true,
            'message' => 'Profil Admin Toko berhasil diperbarui.',
            'data' => $this->serializeAdmin($admin->fresh()),
        ]);
    }

    public function updateStatus(Request $request, $id): JsonResponse
    {
        $admin = $this->findStoreAdmin($id);
        if (!$admin) {
            return response()->json([
                'success' => false,
                'message' => 'Akun Admin Toko tidak ditemukan atau bukan role Admin Toko.',
            ], 404);
        }

        $validator = Validator::make($request->all(), [
            'is_active' => 'required|boolean',
        ]);

        if ($validator->fails()) {
            return response()->json([
                'success' => false,
                'message' => 'Status aktif akun wajib berupa boolean.',
                'errors' => $validator->errors(),
            ], 422);
        }

        $actor = $request->user();
        $nextActive = (bool) $request->boolean('is_active');
        $prevActive = (bool) $admin->is_active;

        $updates = [
            'is_active' => $nextActive,
        ];

        if (!$nextActive) {
            $updates['deactivated_at'] = now();
            $updates['deactivated_by'] = (int) $actor->id_user;
            $updates['remember_token'] = null;
        }

        $admin->update($updates);

        // Jika dinonaktifkan: cabut seluruh Sanctum token dan sesi aktif secara permanen
        if (!$nextActive) {
            $this->revokeAllAdminSessions($admin);
        }

        $this->auditService->record(
            actor: $actor,
            action: $nextActive ? 'store_admin.activated' : 'store_admin.deactivated',
            targetType: 'user',
            targetId: $admin->id_user,
            summary: $nextActive
                ? "Akun Admin Toko '{$admin->full_name}' diaktifkan kembali."
                : "Akun Admin Toko '{$admin->full_name}' dinonaktifkan dan seluruh sesi dicabut.",
            changes: ['is_active_before' => $prevActive, 'is_active_after' => $nextActive],
            ipAddress: $request->ip()
        );

        return response()->json([
            'success' => true,
            'message' => $nextActive
                ? 'Akun Admin Toko berhasil diaktifkan kembali. Admin perlu melakukan login baru.'
                : 'Akun Admin Toko berhasil dinonaktifkan dan seluruh sesi aktif telah dicabut.',
            'data' => $this->serializeAdmin($admin->fresh()),
        ]);
    }

    public function resetPassword(Request $request, $id): JsonResponse
    {
        $admin = $this->findStoreAdmin($id);
        if (!$admin) {
            return response()->json([
                'success' => false,
                'message' => 'Akun Admin Toko tidak ditemukan.',
            ], 404);
        }

        $validator = Validator::make($request->all(), [
            'password' => ['required', 'string', 'confirmed', Password::min(8)->letters()->numbers()],
        ]);

        if ($validator->fails()) {
            return response()->json([
                'success' => false,
                'message' => 'Password sementara baru tidak memenuhi kebijakan keamanan (minimal 8 karakter, huruf dan angka).',
                'errors' => $validator->errors(),
            ], 422);
        }

        $admin->update([
            'password' => Hash::make((string) $request->input('password')),
            'must_change_password' => true,
            'remember_token' => null,
        ]);

        // Cabut seluruh sesi lama setelah reset password
        $this->revokeAllAdminSessions($admin);

        $this->auditService->record(
            actor: $request->user(),
            action: 'store_admin.password_reset',
            targetType: 'user',
            targetId: $admin->id_user,
            summary: "Reset password sementara dilakukan untuk Admin Toko '{$admin->full_name}'.",
            changes: ['must_change_password' => true, 'sessions_revoked' => true],
            ipAddress: $request->ip()
        );

        return response()->json([
            'success' => true,
            'message' => 'Password sementara Admin Toko berhasil diperbarui dan sesi lama dicabut. Catatan: pengiriman email SMTP belum dikonfigurasi; serahkan kredensial secara aman.',
            'data' => $this->serializeAdmin($admin->fresh()),
        ]);
    }

    private function findStoreAdmin($id): ?User
    {
        if (!ctype_digit((string) $id)) {
            return null;
        }
        return User::where('id_user', (int) $id)
            ->where('role', 'admin')
            ->first();
    }

    private function revokeAllAdminSessions(User $admin): void
    {
        // 1. Cabut semua Sanctum personal access tokens
        $admin->tokens()->delete();

        // 2. Cabut sesi database jika driver database digunakan
        if (config('session.driver') === 'database') {
            try {
                DB::table(config('session.table', 'sessions'))
                    ->where('user_id', (int) $admin->id_user)
                    ->delete();
            } catch (\Throwable) {
            }
        }

        // 3. Cabut sesi file Laravel yang memuat user_id ini
        if (config('session.driver') === 'file') {
            $dir = (string) config('session.files', storage_path('framework/sessions'));
            if (is_dir($dir)) {
                $targetId = (int) $admin->id_user;
                foreach (glob($dir . DIRECTORY_SEPARATOR . '*') ?: [] as $file) {
                    if (!is_file($file)) {
                        continue;
                    }
                    $raw = @file_get_contents($file);
                    if (!is_string($raw) || !str_contains($raw, 'login_web_')) {
                        continue;
                    }
                    $decoded = @unserialize($raw, ['allowed_classes' => false]);
                    if (!is_array($decoded)) {
                        continue;
                    }
                    foreach ($decoded as $k => $v) {
                        if (is_string($k) && str_starts_with($k, 'login_web_') && (int) $v === $targetId) {
                            @unlink($file);
                            break;
                        }
                    }
                }
            }
        }
    }

    private function serializeAdmin(User $admin): array
    {
        return [
            'id_user' => (int) $admin->id_user,
            'full_name' => (string) $admin->full_name,
            'email' => (string) $admin->email,
            'phone_number' => (string) ($admin->phone_number ?? ''),
            'role' => (string) $admin->role,
            'is_active' => (bool) $admin->is_active,
            'must_change_password' => (bool) ($admin->must_change_password ?? false),
            'deactivated_at' => $admin->deactivated_at?->copy()->utc()->toIso8601String(),
            'created_at' => $admin->created_at?->copy()->utc()->toIso8601String(),
        ];
    }
}
