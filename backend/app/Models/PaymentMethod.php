<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;

class PaymentMethod extends Model
{
    use HasFactory;

    protected $table = 'payment_methods';
    protected $primaryKey = 'id_payment_method';
    public $timestamps = false;

    protected $fillable = [
        'method_name',
        'method_type',
        'bank_code',
        'admin_fee',
        'logo_url',
        'is_active',
    ];

    protected $casts = [
        'admin_fee' => 'integer',
        'is_active' => 'boolean',
    ];
}

