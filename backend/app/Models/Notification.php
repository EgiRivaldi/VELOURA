<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class Notification extends Model
{
    use HasFactory;

    protected $table = 'notifications';
    protected $primaryKey = 'id_notification';
    public $timestamps = false;

    protected $fillable = [
        'id_user',
        'type',
        'related_order_id',
        'event_key',
        'title',
        'message',
        'is_read',
        'read_at',
        'created_at',
    ];

    protected $casts = [
        'id_user' => 'integer',
        'related_order_id' => 'integer',
        'is_read' => 'boolean',
        'read_at' => 'datetime',
        'created_at' => 'datetime',
    ];

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class, 'id_user', 'id_user');
    }

    public function order(): BelongsTo
    {
        return $this->belongsTo(Order::class, 'related_order_id', 'id_order');
    }
}

