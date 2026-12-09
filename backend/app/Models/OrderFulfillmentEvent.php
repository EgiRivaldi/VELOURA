<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class OrderFulfillmentEvent extends Model
{
    protected $table = 'order_fulfillment_events';
    protected $primaryKey = 'id_event';
    public $timestamps = false;

    protected $fillable = [
        'id_order',
        'actor_id',
        'actor_role',
        'action',
        'from_status',
        'to_status',
        'notes',
        'created_at',
    ];

    protected $casts = [
        'id_order' => 'integer',
        'actor_id' => 'integer',
        'created_at' => 'datetime',
    ];

    public function order(): BelongsTo
    {
        return $this->belongsTo(Order::class, 'id_order', 'id_order');
    }
}
