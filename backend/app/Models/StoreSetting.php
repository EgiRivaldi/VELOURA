<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class StoreSetting extends Model
{
    protected $table = 'store_settings';
    protected $primaryKey = 'id_setting';

    protected $fillable = [
        'store_name',
        'pickup_address',
        'contact_phone',
        'contact_email',
        'operating_hours',
        'pickup_instructions',
        'low_stock_threshold',
        'updated_by',
    ];

    protected $casts = [
        'low_stock_threshold' => 'integer',
        'updated_by' => 'integer',
        'created_at' => 'datetime',
        'updated_at' => 'datetime',
    ];
}
