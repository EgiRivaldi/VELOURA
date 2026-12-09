<?php

namespace App\Console\Commands;

use App\Services\Transaction\OrderReservationService;
use Illuminate\Console\Command;

class ExpireOrdersCommand extends Command
{
    protected $signature = 'veloura:expire-orders';

    protected $description = 'Melepaskan reservasi stok untuk pesanan unpaid yang telah melewati batas waktu reservasi';

    public function handle(OrderReservationService $reservationService): int
    {
        $expiredCount = $reservationService->expireDueOrders();

        $this->info("Selesai memeriksa kedaluwarsa reservasi. Pesanan kedaluwarsa yang dilepaskan: {$expiredCount}");

        return self::SUCCESS;
    }
}
