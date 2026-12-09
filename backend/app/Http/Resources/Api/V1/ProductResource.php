<?php

namespace App\Http\Resources\Api\V1;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class ProductResource extends JsonResource
{
    public function __construct($resource, private readonly bool $adminMode = false)
    {
        parent::__construct($resource);
    }

    public function toArray(Request $request): array
    {
        if ($this->adminMode && $this->relationLoaded('variants')) {
            $variants = $this->variants;
        } elseif ($this->relationLoaded('activeVariants')) {
            $variants = $this->activeVariants;
        } elseif ($this->relationLoaded('variants')) {
            $variants = $this->variants->where('is_active', true)->values();
        } else {
            $variants = collect();
        }

        $activeVariants = $variants->where('is_active', true)->values();
        $physicalStock = $activeVariants->isNotEmpty()
            ? (int) $activeVariants->sum('stock')
            : (int) $this->stock;
        $reservedStock = $activeVariants->isNotEmpty()
            ? (int) $activeVariants->sum('reserved_stock')
            : 0;
        $availableStock = $activeVariants->isNotEmpty()
            ? (int) $activeVariants->sum(fn ($v) => $v->available_stock)
            : max(0, $physicalStock - $reservedStock);

        $data = [
            'id_product' => (int) $this->id_product,
            'id_category' => (int) $this->id_category,
            'category_name' => (string) ($this->category?->category_name ?? ''),
            'product_name' => (string) $this->product_name,
            'price' => (int) $this->price,
            'original_price' => $this->original_price !== null ? (int) $this->original_price : null,
            'stock' => $physicalStock,
            'reserved_stock' => $reservedStock,
            'available_stock' => $availableStock,
            'sizes' => (string) ($this->sizes ?? ''),
            'colors' => (string) ($this->colors ?? ''),
            'size_list' => $this->size_list,
            'color_list' => $this->color_list,
            'description' => (string) ($this->description ?? ''),
            'image_url' => self::resolveImageUrl($this->image_url, $request),
            'is_available' => (bool) $this->is_available,
            'created_at' => $this->created_at?->toIso8601String(),
            'updated_at' => $this->updated_at?->toIso8601String(),
            'variants' => ProductVariantResource::collection($variants)->resolve($request),
        ];

        if ($this->adminMode) {
            if (isset($this->order_items_count)) {
                $data['has_order_history'] = ((int) $this->order_items_count) > 0;
            }
            if ($this->relationLoaded('stockAdjustments')) {
                $data['recent_stock_adjustments'] = StockAdjustmentResource::collection(
                    $this->stockAdjustments
                )->resolve($request);
            }
        }

        return $data;
    }

    public static function resolveImageUrl(?string $rawUrl, Request $request): string
    {
        $url = trim((string) ($rawUrl ?? ''));
        if ($url === '') {
            return '';
        }

        if (str_starts_with($url, '/api/v1/media/products/')) {
            return rtrim($request->getSchemeAndHttpHost(), '/') . $url;
        }

        return $url;
    }
}
