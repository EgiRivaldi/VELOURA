<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

class Payment extends Model
{
    use HasFactory;

    public const ATTEMPT_CREATING = 'creating';
    public const ATTEMPT_PENDING = 'pending';
    public const ATTEMPT_UNKNOWN = 'unknown';
    public const ATTEMPT_SETTLED = 'settled';
    public const ATTEMPT_EXPIRED = 'expired';
    public const ATTEMPT_CANCELLED = 'cancelled';
    public const ATTEMPT_DENIED = 'denied';
    public const ATTEMPT_RECONCILIATION_REQUIRED = 'reconciliation_required';
    public const ATTEMPT_REFUND_REVIEW = 'refund_review';

    public const RECONCILE_NONE = 'none';
    public const RECONCILE_REQUIRED = 'required';
    public const RECONCILE_RESOLVED = 'resolved';

    protected $table = 'payments';
    protected $primaryKey = 'id_payment';
    public $timestamps = true;

    protected $fillable = [
        'id_order',
        'active_order_lock',
        'id_payment_method',
        'gateway_provider',
        'gateway_environment',
        'external_order_id',
        'external_transaction_id',
        'payment_type',
        'acquirer',
        'payment_code',
        'qr_image_url',
        'qr_string',
        'proof_image_url',
        'amount_to_pay',
        'currency',
        'attempt_number',
        'is_active_attempt',
        'attempt_status',
        'payment_status',
        'gateway_status',
        'fraud_status',
        'gateway_ref',
        'gateway_event_ref',
        'idempotency_key',
        'paid_at',
        'settled_at',
        'last_status_checked_at',
        'reconciliation_status',
        'reconciliation_notes',
        'status_check_attempts',
        'inventory_committed_at',
        'expired_at',
    ];

    protected $casts = [
        'id_order' => 'integer',
        'active_order_lock' => 'integer',
        'id_payment_method' => 'integer',
        'amount_to_pay' => 'integer',
        'attempt_number' => 'integer',
        'is_active_attempt' => 'boolean',
        'status_check_attempts' => 'integer',
        'paid_at' => 'datetime',
        'settled_at' => 'datetime',
        'last_status_checked_at' => 'datetime',
        'inventory_committed_at' => 'datetime',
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

    public function events(): HasMany
    {
        return $this->hasMany(PaymentEvent::class, 'id_payment', 'id_payment')
            ->orderByDesc('id_payment_event');
    }

    public function isInFlight(): bool
    {
        return in_array($this->attempt_status, [
            self::ATTEMPT_CREATING,
            self::ATTEMPT_PENDING,
            self::ATTEMPT_UNKNOWN,
        ], true);
    }

    public function isTerminal(): bool
    {
        return in_array($this->attempt_status, [
            self::ATTEMPT_SETTLED,
            self::ATTEMPT_EXPIRED,
            self::ATTEMPT_CANCELLED,
            self::ATTEMPT_DENIED,
        ], true);
    }
}
