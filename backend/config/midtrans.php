<?php

return [
    /*
    |--------------------------------------------------------------------------
    | Midtrans Core API QRIS Configuration — VELOURA (Sandbox Only Phase 5)
    |--------------------------------------------------------------------------
    |
    | Kredensial dibaca wyłącznie dari environment (.env). Jangan pernah
    | menempatkan Server Key atau Signature Secret Key dalam source code.
    |
    */

    'enabled' => filter_var(env('MIDTRANS_ENABLED', false), FILTER_VALIDATE_BOOLEAN),

    // Phase 5: Enforce Sandbox-only! Jika env bernilai true, aplikasi menolak request Production.
    'is_production' => filter_var(env('MIDTRANS_IS_PRODUCTION', false), FILTER_VALIDATE_BOOLEAN),
    'allow_production' => false,

    'merchant_id' => trim((string) env('MIDTRANS_MERCHANT_ID', '')),
    'server_key' => trim((string) env('MIDTRANS_SERVER_KEY', '')),
    'signature_secret_key' => trim((string) env('MIDTRANS_SIGNATURE_SECRET_KEY', '')),

    'sandbox_base_url' => rtrim((string) env('MIDTRANS_SANDBOX_BASE_URL', 'https://api.sandbox.midtrans.com'), '/'),
    'acquirer' => trim((string) env('MIDTRANS_ACQUIRER', 'gopay')),

    'connect_timeout' => max(1, (int) env('MIDTRANS_CONNECT_TIMEOUT', 5)),
    'request_timeout' => max(3, (int) env('MIDTRANS_REQUEST_TIMEOUT', 15)),
    'payment_expiry_minutes' => max(1, (int) env('MIDTRANS_PAYMENT_EXPIRY_MINUTES', 30)),

    // Opsional CA bundle lokal (default mengikuti PHP curl.cainfo / system CA store; TLS selalu diverifikasi)
    'ca_bundle' => trim((string) env('MIDTRANS_CA_BUNDLE', env('FIREBASE_CA_BUNDLE', ''))),

    // Allowlist exact hostname resmi Midtrans Core API Sandbox (anti-SSRF).
    'allowed_sandbox_hosts' => [
        'api.sandbox.midtrans.com',
    ],

    // Allowlist host resmi Midtrans Sandbox untuk proxy gambar QRIS aman (anti-SSRF).
    // Hanya host Sandbox terverifikasi; domain Production tidak diizinkan pada mode Sandbox.
    'allowed_qr_hosts' => [
        'api.sandbox.midtrans.com',
        'merchants-app.sbx.midtrans.com',
    ],
];
