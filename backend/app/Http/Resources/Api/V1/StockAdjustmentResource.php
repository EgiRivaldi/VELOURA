<?php

namespace App\Http\Resources\Api\V1;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class StockAdjustmentResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id_adjustment' => (int) $this->id_adjustment,
            'id_product' => (int) $this->id_product,
            'id_variant' => (int) $this->id_variant,
            'variant_sku' => $this->relationLoaded('variant') ? ($this->variant?->sku ?? '') : null,
            'variant_label' => $this->relationLoaded('variant') && $this->variant
                ? trim($this->variant->color . ' / ' . $this->variant->size)
                : null,
            'adjusted_by' => $this->adjusted_by !== null ? (int) $this->adjusted_by : null,
            'adjusted_by_name' => $this->relationLoaded('adjustedByUser')
                ? ($this->adjustedByUser?->full_name ?? 'Sistem')
                : null,
            'previous_stock' => (int) $this->previous_stock,
            'new_stock' => (int) $this->new_stock,
            'delta' => (int) $this->delta,
            'reason' => (string) $this->reason,
            'created_at' => $this->created_at?->toIso8601String(),
        ];
    }
}
