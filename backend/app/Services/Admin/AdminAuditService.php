<?php

namespace App\Services\Admin;

use App\Models\AdminAuditLog;
use App\Models\User;

/**
 * Pencatatan audit aktivitas administratif yang disanitasi.
 * Tidak pernah menyimpan password, password_hash, token, secret, atau Pickup Code mentah.
 */
class AdminAuditService
{
    private const BLOCKED_KEYS = [
        'password',
        'password_hash',
        'password_confirmation',
        'temporary_password',
        'token',
        'secret',
        'server_key',
        'signature_secret_key',
        'pickup_code',
        'pickup_code_encrypted',
    ];

    public function record(
        User $actor,
        string $action,
        string $targetType,
        string|int|null $targetId,
        string $summary,
        array $changes = [],
        ?string $ipAddress = null
    ): AdminAuditLog {
        return AdminAuditLog::create([
            'actor_id' => (int) $actor->id_user,
            'actor_role' => (string) $actor->role,
            'action' => mb_substr($action, 0, 60),
            'target_type' => mb_substr($targetType, 0, 40),
            'target_id' => $targetId !== null ? mb_substr((string) $targetId, 0, 60) : null,
            'summary' => mb_substr($summary, 0, 255),
            'changes_json' => $this->sanitize($changes),
            'ip_address' => $ipAddress !== null ? mb_substr($ipAddress, 0, 45) : null,
            'created_at' => now(),
        ]);
    }

    private function sanitize(array $data): array
    {
        $clean = [];
        foreach ($data as $key => $value) {
            $lower = strtolower((string) $key);
            if (in_array($lower, self::BLOCKED_KEYS, true)) {
                continue;
            }
            if (is_array($value)) {
                $clean[$key] = $this->sanitize($value);
            } else {
                $clean[$key] = $value;
            }
        }
        return $clean;
    }
}
