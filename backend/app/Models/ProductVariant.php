<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

class ProductVariant extends Model
{
    use HasFactory;

    protected $table = 'product_variants';
    protected $primaryKey = 'id_variant';
    public $timestamps = true;

    protected $fillable = [
        'id_product',
        'sku',
        'size',
        'color',
        'stock',
        'reserved_stock',
        'is_active',
    ];

    protected $casts = [
        'id_product' => 'integer',
        'stock' => 'integer',
        'reserved_stock' => 'integer',
        'is_active' => 'boolean',
    ];

    protected $appends = [
        'available_stock',
    ];

    public function product(): BelongsTo
    {
        return $this->belongsTo(Product::class, 'id_product', 'id_product');
    }

    public function orderItems(): HasMany
    {
        return $this->hasMany(OrderItem::class, 'id_variant', 'id_variant');
    }

    public function stockAdjustments(): HasMany
    {
        return $this->hasMany(StockAdjustment::class, 'id_variant', 'id_variant')
            ->orderByDesc('id_adjustment');
    }

    public function getAvailableStockAttribute(): int
    {
        return max(0, (int) $this->stock - (int) $this->reserved_stock);
    }
}
