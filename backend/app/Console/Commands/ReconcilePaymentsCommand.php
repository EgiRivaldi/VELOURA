<?php

namespace App\Console\Commands;

use App\Services\Payment\PaymentReconciliationService;
use Illuminate\Console\Command;

class ReconcilePaymentsCommand extends Command
{
    protected $signature = 'veloura:reconcile-payments {--limit=50 : Maksimum payment attempt per batch}';

    protected $description = 'Rekonsiliasi payment attempt Midtrans Sandbox (creating, pending, unknown) secara aman dan idempotent';

    public function handle(PaymentReconciliationService $reconciliationService): int
    {
        $limit = max(1, (int) $this->option('limit'));
        $summary = $reconciliationService->reconcile($limit);

        $this->info(sprintf(
            'Rekonsiliasi Midtrans selesai: checked=%d, settled=%d, expired_or_cancelled=%d, failed=%d',
            $summary['checked'],
            $summary['settled'],
            $summary['expired_or_cancelled'],
            $summary['failed']
        ));

        return self::SUCCESS;
    }
}
