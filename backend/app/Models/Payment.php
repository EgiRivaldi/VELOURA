<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class Payment extends Model
{
    use HasFactory;

    protected $table = 'payments';
    protected $primaryKey = 'id_payment';
    public $timestamps = true;

    protected $fillable = [
        'id_order',
        'id_payment_method',
        'gateway_provider',
        'gateway_environment',
        'external_order_id',
        'external_transaction_id',
        'payment_type',
        'payment_code',
        'proof_image_url',
        'amount_to_pay',
        'currency',
        'attempt_number',
        'is_active_attempt',
        'payment_status',
        'gateway_ref',
        'gateway_event_ref',
        'idempotency_key',
        'paid_at',
        'settled_at',
        'expired_at',
    ];

    protected $casts = [
        'id_order' => 'integer',
        'id_payment_method' => 'integer',
        'amount_to_pay' => 'integer',
        'attempt_number' => 'integer',
        'is_active_attempt' => 'boolean',
        'paid_at' => 'datetime',
        'settled_at' => 'datetime',
        'expired_at' => 'datetime',
    ];

    public function order(): BelongsTo
    {
        return $this->belongsTo(Order::class, 'id_order', 'id_order');
    }

    public function paymentMethod(): BelongsTo
    {
        return $this->belongsTo(PaymentMethod::class, 'id_payment_method', 'id_payment_method');
    }
}
