<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class Cart extends Model
{
    use HasFactory;

    protected $table = 'carts';
    protected $primaryKey = 'id_cart';
    public $timestamps = false;

    protected $fillable = [
        'id_user',
        'id_product',
        'id_variant',
        'selected_size',
        'selected_color',
        'quantity',
        'unit_price_snapshot',
        'added_at',
        'updated_at',
    ];

    protected $casts = [
        'id_user' => 'integer',
        'id_product' => 'integer',
        'id_variant' => 'integer',
        'quantity' => 'integer',
        'unit_price_snapshot' => 'integer',
        'added_at' => 'datetime',
        'updated_at' => 'datetime',
    ];

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class, 'id_user', 'id_user');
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
