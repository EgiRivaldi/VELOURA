<?php

namespace App\Http\Resources\Api\V1;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class ProductVariantResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id_variant' => (int) $this->id_variant,
            'id_product' => (int) $this->id_product,
            'sku' => (string) $this->sku,
            'size' => (string) $this->size,
            'color' => (string) $this->color,
            'stock' => (int) $this->stock,
            'reserved_stock' => (int) $this->reserved_stock,
            'available_stock' => (int) $this->available_stock,
            'is_active' => (bool) $this->is_active,
        ];
    }
}
