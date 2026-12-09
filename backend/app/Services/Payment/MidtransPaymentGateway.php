<?php

namespace App\Services\Payment;

use App\Models\Order;
use App\Models\Payment;
use App\Services\Transaction\PaymentGatewayInterface;

class MidtransPaymentGateway implements PaymentGatewayInterface
{
    public function __construct(
        private readonly PaymentService $paymentService,
    ) {
    }

    public function providerName(): string
    {
        return 'midtrans';
    }

    public function isEnabled(): bool
    {
        return config('midtrans.enabled') === true && config('midtrans.is_production') !== true;
    }

    public function createQrisCharge(Order $order, string $idempotencyKey): Payment
    {
        return $this->paymentService->initiateOrGetQrisPayment($order, $order->user, $idempotencyKey);
    }
}
