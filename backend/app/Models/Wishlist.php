<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class Wishlist extends Model
{
    protected $table = 'wishlists';
    protected $primaryKey = 'id_wishlist';
    public $timestamps = false;

    protected $fillable = [
        'id_user',
        'id_product',
        'created_at',
    ];

    protected $casts = [
        'id_user' => 'integer',
        'id_product' => 'integer',
        'created_at' => 'datetime',
    ];

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class, 'id_user', 'id_user');
    }

    public function product(): BelongsTo
    {
        return $this->belongsTo(Product::class, 'id_product', 'id_product');
    }
}
