<?php

namespace App\Console\Commands;

use App\Services\Payment\MidtransClient;
use App\Services\Payment\MidtransException;
use Illuminate\Console\Command;

class CheckMidtransCommand extends Command
{
    protected $signature = 'veloura:check-midtrans {--live : Uji konektivitas TLS & autentikasi ke Midtrans Sandbox tanpa membuat transaksi}';

    protected $description = 'Diagnostik aman konfigurasi Midtrans Sandbox (tanpa mencetak secret dan tanpa membuat charge)';

    public function handle(MidtransClient $client): int
    {
        $enabled = config('midtrans.enabled') === true;
        $isProduction = config('midtrans.is_production') === true;
        $hasMerchant = trim((string) config('midtrans.merchant_id', '')) !== '';
        $hasServerKey = trim((string) config('midtrans.server_key', '')) !== '';
        $hasSigSecret = trim((string) config('midtrans.signature_secret_key', '')) !== '';

        $this->line('=== VELOURA Midtrans Sandbox Diagnostics ===');
        $this->line('MIDTRANS_ENABLED              : ' . ($enabled ? 'true' : 'false'));
        $this->line('MIDTRANS_IS_PRODUCTION        : ' . ($isProduction ? 'true (BLOCKED ON PHASE 5)' : 'false (Sandbox)'));
        $this->line('MIDTRANS_MERCHANT_ID          : ' . ($hasMerchant ? 'PRESENT' : 'MISSING'));
        $this->line('MIDTRANS_SERVER_KEY           : ' . ($hasServerKey ? 'PRESENT' : 'MISSING'));
        $this->line('MIDTRANS_SIGNATURE_SECRET_KEY : ' . ($hasSigSecret ? 'PRESENT' : 'MISSING'));
        $this->line('MIDTRANS_ACQUIRER             : ' . (string) config('midtrans.acquirer', 'gopay'));
        $this->line('SANDBOX_BASE_URL              : ' . (string) config('midtrans.sandbox_base_url'));

        if ($isProduction) {
            $this->error('FAIL: MIDTRANS_IS_PRODUCTION=true tidak diizinkan pada Phase 5.');
            return self::FAILURE;
        }

        if (!$hasServerKey || !$hasSigSecret) {
            $this->error('FAIL: Kredensial Sandbox belum lengkap di backend/.env.');
            return self::FAILURE;
        }

        if (!$this->option('live')) {
            $this->info('Config check PASS. Jalankan dengan --live untuk menguji konektivitas TLS & autentikasi Sandbox.');
            return self::SUCCESS;
        }

        $this->line('Menguji GET /v2/VELOURA-DIAG-CHECK-000/status (read-only, tanpa membuat transaksi)...');
        try {
            $resp = $client->getStatus('VELOURA-DIAG-CHECK-000');
            if ($resp['not_found'] === true || $resp['http_status'] === 200) {
                $this->info('LIVE SANDBOX CONNECTIVITY & AUTH: PASS (TLS terverifikasi, Server Key diterima oleh Midtrans Sandbox).');
                return self::SUCCESS;
            }
            $this->warn('Respons tidak terduga (HTTP ' . $resp['http_status'] . ').');
            return self::FAILURE;
        } catch (MidtransException $e) {
            $this->error("LIVE SANDBOX CHECK FAILED [{$e->errorCode}]: {$e->getMessage()}");
            return self::FAILURE;
        }
    }
}
