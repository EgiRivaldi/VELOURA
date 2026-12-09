<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

class Product extends Model
{
    use HasFactory;

    protected $table = 'products';
    protected $primaryKey = 'id_product';
    public $timestamps = false;

    const CREATED_AT = 'created_at';
    const UPDATED_AT = 'updated_at';

    protected $fillable = [
        'id_category',
        'product_name',
        'price',
        'original_price',
        'stock',
        'sizes',
        'colors',
        'description',
        'image_url',
        'is_available',
        'created_at',
        'updated_at',
    ];

    protected $casts = [
        'id_category' => 'integer',
        'price' => 'integer',
        'original_price' => 'integer',
        'stock' => 'integer',
        'is_available' => 'boolean',
        'created_at' => 'datetime',
        'updated_at' => 'datetime',
    ];

    protected $appends = [
        'size_list',
        'color_list',
        'total_available_stock',
    ];

    public function category(): BelongsTo
    {
        return $this->belongsTo(Category::class, 'id_category', 'id_category');
    }

    public function variants(): HasMany
    {
        return $this->hasMany(ProductVariant::class, 'id_product', 'id_product');
    }

    public function activeVariants(): HasMany
    {
        return $this->hasMany(ProductVariant::class, 'id_product', 'id_product')->where('is_active', true);
    }

    public function orderItems(): HasMany
    {
        return $this->hasMany(OrderItem::class, 'id_product', 'id_product');
    }

    public function stockAdjustments(): HasMany
    {
        return $this->hasMany(StockAdjustment::class, 'id_product', 'id_product')
            ->orderByDesc('id_adjustment');
    }

    public function getSizeListAttribute(): array
    {
        if (empty(trim($this->sizes ?? ''))) {
            return ['One Size'];
        }
        $parts = array_map('trim', explode(',', $this->sizes));
        return array_values(array_filter($parts));
    }

    public function getColorListAttribute(): array
    {
        if (empty(trim($this->colors ?? ''))) {
            return ['Default'];
        }
        $parts = array_map('trim', explode(',', $this->colors));
        return array_values(array_filter($parts));
    }

    public function getTotalAvailableStockAttribute(): int
    {
        if ($this->relationLoaded('activeVariants') && $this->activeVariants->isNotEmpty()) {
            return (int) $this->activeVariants->sum(fn ($variant) => $variant->available_stock);
        }

        if ($this->relationLoaded('variants') && $this->variants->isNotEmpty()) {
            return (int) $this->variants
                ->where('is_active', true)
                ->sum(fn ($variant) => $variant->available_stock);
        }

        return max(0, (int) $this->stock);
    }

    public function getTotalReservedStockAttribute(): int
    {
        if ($this->relationLoaded('activeVariants') && $this->activeVariants->isNotEmpty()) {
            return (int) $this->activeVariants->sum('reserved_stock');
        }

        if ($this->relationLoaded('variants') && $this->variants->isNotEmpty()) {
            return (int) $this->variants->where('is_active', true)->sum('reserved_stock');
        }

        return 0;
    }

    /**
     * Sinkronisasi nilai agregat stock, sizes, dan colors dari varian aktif.
     */
    public function syncAggregateStock(): void
    {
        $active = $this->variants()->where('is_active', true)->get();
        $sum = (int) $active->sum('stock');

        $sizes = $active->pluck('size')->map(fn ($s) => trim((string) $s))->filter()->unique()->values()->all();
        $colors = $active->pluck('color')->map(fn ($c) => trim((string) $c))->filter()->unique()->values()->all();

        $updates = [
            'stock' => $sum,
            'updated_at' => now(),
        ];

        if (!empty($sizes)) {
            $updates['sizes'] = mb_substr(implode(', ', $sizes), 0, 100);
        }
        if (!empty($colors)) {
            $updates['colors'] = mb_substr(implode(', ', $colors), 0, 100);
        }

        $this->update($updates);
    }
}
