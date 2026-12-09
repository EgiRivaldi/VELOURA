<?php

namespace App\Services\Transaction;

use App\Models\Order;
use App\Models\Payment;

/**
 * Kontrak abstraksi Payment Gateway VELOURA.
 *
 * Memisahkan OrderReservationService (Phase 4) dari implementasi
 * Midtrans Core API QRIS yang akan dihubungkan pada Phase 5.
 */
interface PaymentGatewayInterface
{
    public function providerName(): string;

    public function isEnabled(): bool;

    /**
     * Inisiasi attempt pembayaran QRIS untuk sebuah order.
     * Implementasi nyata akan disambungkan ke Midtrans Core API pada Phase 5.
     */
    public function createQrisCharge(Order $order, string $idempotencyKey): Payment;
}
