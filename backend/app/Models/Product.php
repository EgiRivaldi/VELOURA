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

    const UPDATED_AT = 'updated_at';

    protected $fillable = [
        'id_category',
        'product_name',
        'price',
        'stock',
        'sizes',
        'colors',
        'description',
        'image_url',
        'is_available',
        'updated_at',
    ];

    protected $casts = [
        'price' => 'integer',
        'stock' => 'integer',
        'is_available' => 'boolean',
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
            return $this->activeVariants->sum(function ($variant) {
                return $variant->available_stock;
            });
        }

        if ($this->relationLoaded('variants') && $this->variants->isNotEmpty()) {
            return $this->variants->where('is_active', true)->sum(function ($variant) {
                return $variant->available_stock;
            });
        }

        return (int) $this->stock;
    }

    /**
     * Sinkronisasi nilai agregat stock dari varian-varian aktifnya.
     */
    public function syncAggregateStock(): void
    {
        $sum = $this->variants()->where('is_active', true)->sum('stock');
        $this->update(['stock' => $sum]);
    }
}

