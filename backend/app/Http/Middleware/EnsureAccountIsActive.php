<?php

namespace App\Http\Middleware;

use Closure;
use Illuminate\Http\Request;

class EnsureAccountIsActive
{
    public function handle(Request $request, Closure $next)
    {
        $user = $request->user();

        if ($user && !$user->is_active) {
            return response()->json([
                'success' => false,
                'code' => 'account_inactive',
                'message' => 'Akun Anda sedang nonaktif. Hubungi administrator VELOURA.',
            ], 403);
        }

        // Penegakan kebijakan first-login password change di sisi backend
        if ($user && (bool) ($user->must_change_password ?? false)) {
            $path = ltrim($request->path(), '/');
            $allowed = in_array($path, [
                'api/v1/auth/me',
                'api/v1/auth/logout',
                'api/v1/auth/change-password',
            ], true);

            if (!$allowed) {
                return response()->json([
                    'success' => false,
                    'code' => 'password_change_required',
                    'message' => 'Anda wajib mengganti password sementara terlebih dahulu sebelum mengakses fitur ini.',
                ], 403);
            }
        }

        return $next($request);
    }
}
