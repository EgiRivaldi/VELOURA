<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class PaymentEvent extends Model
{
    protected $table = 'payment_events';
    protected $primaryKey = 'id_payment_event';
    public $timestamps = false;

    protected $fillable = [
        'id_payment',
        'id_order',
        'source',
        'event_key',
        'gateway_order_id',
        'gateway_transaction_id',
        'gateway_status',
        'status_code',
        'gross_amount',
        'signature_valid',
        'processing_status',
        'notes',
        'created_at',
        'processed_at',
    ];

    protected $casts = [
        'id_payment' => 'integer',
        'id_order' => 'integer',
        'signature_valid' => 'boolean',
        'created_at' => 'datetime',
        'processed_at' => 'datetime',
    ];

    public function payment(): BelongsTo
    {
        return $this->belongsTo(Payment::class, 'id_payment', 'id_payment');
    }

    public function order(): BelongsTo
    {
        return $this->belongsTo(Order::class, 'id_order', 'id_order');
    }
}
