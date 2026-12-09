<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class OrderItem extends Model
{
    use HasFactory;

    protected $table = 'order_items';
    protected $primaryKey = 'id_order_item';
    public $timestamps = false;

    protected $fillable = [
        'id_order',
        'id_product',
        'id_variant',
        'product_name_snapshot',
        'product_image_snapshot',
        'variant_sku_snapshot',
        'selected_size',
        'selected_color',
        'quantity',
        'price_at_purchase',
        'original_price_snapshot',
        'line_total',
    ];

    protected $casts = [
        'id_order' => 'integer',
        'id_product' => 'integer',
        'id_variant' => 'integer',
        'quantity' => 'integer',
        'price_at_purchase' => 'integer',
        'original_price_snapshot' => 'integer',
        'line_total' => 'integer',
    ];

    public function order(): BelongsTo
    {
        return $this->belongsTo(Order::class, 'id_order', 'id_order');
    }

    public function product(): BelongsTo
    {
        return $this->belongsTo(Product::class, 'id_product', 'id_product');
    }

    public function variant(): BelongsTo
    {
        return $this->belongsTo(ProductVariant::class, 'id_variant', 'id_variant');
    }
}
