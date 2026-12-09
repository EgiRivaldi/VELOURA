<?php

return [
    /*
    |--------------------------------------------------------------------------
    | Konfigurasi Transaksi & Click & Collect VELOURA
    |--------------------------------------------------------------------------
    */

    // Durasi reservasi stok sebelum pesanan unpaid kedaluwarsa (menit, default 30 menit)
    'reservation_expiration_minutes' => (int) env('VELOURA_RESERVATION_MINUTES', 30),

    // Informasi toko Click & Collect yang dikonfigurasi secara eksplisit (tidak mengarang alamat/kontak palsu)
    'store' => [
        'name' => env('VELOURA_STORE_NAME', 'VELOURA'),
        'address' => env('VELOURA_STORE_ADDRESS', ''),
        'phone' => env('VELOURA_STORE_PHONE', ''),
        'hours' => env('VELOURA_STORE_HOURS', ''),
    ],

    // Status integrasi payment gateway (diatur melalui MIDTRANS_ENABLED pada .env)
    'payment_gateway' => [
        'provider' => env('VELOURA_PAYMENT_PROVIDER', 'midtrans'),
        'environment' => filter_var(env('MIDTRANS_IS_PRODUCTION', false), FILTER_VALIDATE_BOOLEAN)
            ? 'production'
            : 'sandbox',
        'qris_enabled' => filter_var(env('MIDTRANS_ENABLED', false), FILTER_VALIDATE_BOOLEAN),
    ],
];
