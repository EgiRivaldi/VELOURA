<?php

namespace App\Http\Resources\Api\V1;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class NotificationResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id_notification' => (int) $this->id_notification,
            'id_user' => (int) $this->id_user,
            'type' => (string) ($this->type ?? 'system'),
            'related_order_id' => $this->related_order_id !== null ? (int) $this->related_order_id : null,
            'title' => (string) ($this->title ?? ''),
            'message' => (string) ($this->message ?? ''),
            'is_read' => (bool) ($this->is_read ?? false),
            'read_at' => $this->read_at?->copy()->utc()->toIso8601String(),
            'created_at' => $this->created_at?->copy()->utc()->toIso8601String(),
        ];
    }
}
