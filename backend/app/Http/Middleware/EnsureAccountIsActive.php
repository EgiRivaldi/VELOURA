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

        return $next($request);
    }
}
