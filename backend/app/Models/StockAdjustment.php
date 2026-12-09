<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class StockAdjustment extends Model
{
    protected $table = 'stock_adjustments';
    protected $primaryKey = 'id_adjustment';
    public $timestamps = false;

    protected $fillable = [
        'id_product',
        'id_variant',
        'adjusted_by',
        'previous_stock',
        'new_stock',
        'delta',
        'reason',
        'created_at',
    ];

    protected $casts = [
        'id_product' => 'integer',
        'id_variant' => 'integer',
        'adjusted_by' => 'integer',
        'previous_stock' => 'integer',
        'new_stock' => 'integer',
        'delta' => 'integer',
        'created_at' => 'datetime',
    ];

    public function product(): BelongsTo
    {
        return $this->belongsTo(Product::class, 'id_product', 'id_product');
    }

    public function variant(): BelongsTo
    {
        return $this->belongsTo(ProductVariant::class, 'id_variant', 'id_variant');
    }

    public function adjustedByUser(): BelongsTo
    {
        return $this->belongsTo(User::class, 'adjusted_by', 'id_user');
    }
}
