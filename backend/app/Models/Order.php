<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\Relations\HasOne;

class Order extends Model
{
    use HasFactory;

    public const STATUS_PENDING_PAYMENT = 'menunggu_pembayaran';
    public const STATUS_PAID = 'dibayar';
    public const STATUS_PROCESSING = 'diproses';
    public const STATUS_READY_PICKUP = 'siap_diambil';
    public const STATUS_COMPLETED = 'selesai';
    public const STATUS_CANCELLED = 'dibatalkan';
    public const STATUS_EXPIRED = 'kedaluwarsa';

    public const PAYMENT_UNPAID = 'unpaid';
    public const PAYMENT_PENDING = 'pending';
    public const PAYMENT_PAID = 'paid';
    public const PAYMENT_CANCELLED = 'cancelled';
    public const PAYMENT_EXPIRED = 'expired';

    public const RESERVATION_RESERVED = 'reserved';
    public const RESERVATION_RELEASED = 'released';
    public const RESERVATION_COMMITTED = 'committed';
    public const RESERVATION_EXPIRED = 'expired';

    protected $table = 'orders';
    protected $primaryKey = 'id_order';
    public $timestamps = false;

    protected $fillable = [
        'invoice_number',
        'id_user',
        'subtotal_price',
        'discount_total',
        'admin_fee',
        'grand_total',
        'pickup_code',
        'pickup_code_hash',
        'pickup_code_encrypted',
        'pickup_code_issued_at',
        'pickup_code_redeemed_at',
        'order_status',
        'payment_status',
        'reservation_status',
        'reservation_expires_at',
        'handled_by_admin',
        'prepared_by_admin',
        'handed_over_by_admin',
        'order_date',
        'ready_at',
        'picked_up_at',
        'notes',
        'cancel_reason',
        'cancelled_at',
        'expired_at',
        'idempotency_key',
        'idempotency_fingerprint',
    ];

    protected $casts = [
        'id_user' => 'integer',
        'subtotal_price' => 'integer',
        'discount_total' => 'integer',
        'admin_fee' => 'integer',
        'grand_total' => 'integer',
        'handled_by_admin' => 'integer',
        'prepared_by_admin' => 'integer',
        'handed_over_by_admin' => 'integer',
        'order_date' => 'datetime',
        'ready_at' => 'datetime',
        'picked_up_at' => 'datetime',
        'pickup_code_issued_at' => 'datetime',
        'pickup_code_redeemed_at' => 'datetime',
        'reservation_expires_at' => 'datetime',
        'cancelled_at' => 'datetime',
        'expired_at' => 'datetime',
    ];

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class, 'id_user', 'id_user');
    }

    public function admin(): BelongsTo
    {
        return $this->belongsTo(User::class, 'handled_by_admin', 'id_user');
    }

    public function preparedByAdmin(): BelongsTo
    {
        return $this->belongsTo(User::class, 'prepared_by_admin', 'id_user');
    }

    public function handedOverByAdmin(): BelongsTo
    {
        return $this->belongsTo(User::class, 'handed_over_by_admin', 'id_user');
    }

    public function fulfillmentEvents(): HasMany
    {
        return $this->hasMany(OrderFulfillmentEvent::class, 'id_order', 'id_order');
    }

    public function items(): HasMany
    {
        return $this->hasMany(OrderItem::class, 'id_order', 'id_order');
    }

    public function payment(): HasOne
    {
        return $this->hasOne(Payment::class, 'id_order', 'id_order')
            ->orderByDesc('id_payment');
    }

    public function payments(): HasMany
    {
        return $this->hasMany(Payment::class, 'id_order', 'id_order')
            ->orderByDesc('id_payment');
    }
}
