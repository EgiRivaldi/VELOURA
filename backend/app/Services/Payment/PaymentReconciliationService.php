<?php

namespace App\Services\Payment;

use App\Models\Order;
use App\Models\Payment;

class PaymentReconciliationService
{
    private const MAX_BATCH_SIZE = 50;
    private const MAX_STATUS_CHECKS = 20;

    public function __construct(
        private readonly PaymentService $paymentService,
    ) {
    }

    /**
     * Rekonsiliasi payment attempt creating, pending, dan unknown secara bounded & idempotent.
     *
     * @return array{checked: int, settled: int, expired_or_cancelled: int, failed: int}
     */
    public function reconcile(int $limit = self::MAX_BATCH_SIZE): array
    {
        $batchSize = max(1, min($limit, self::MAX_BATCH_SIZE));

        $candidates = Payment::with('order')
            ->whereIn('attempt_status', [
                Payment::ATTEMPT_CREATING,
                Payment::ATTEMPT_PENDING,
                Payment::ATTEMPT_UNKNOWN,
            ])
            ->where('status_check_attempts', '<', self::MAX_STATUS_CHECKS)
            ->orderBy('id_payment', 'asc')
            ->limit($batchSize)
            ->get();

        $summary = [
            'checked' => 0,
            'settled' => 0,
            'expired_or_cancelled' => 0,
            'failed' => 0,
        ];

        foreach ($candidates as $payment) {
            $summary['checked']++;
            try {
                $order = $payment->order;
                $isPastDeadline = $order !== null
                    && $order->reservation_expires_at !== null
                    && $order->reservation_expires_at->isPast();

                if ($isPastDeadline && $payment->attempt_status === Payment::ATTEMPT_PENDING) {
                    $expired = $this->paymentService->expireOrderWithMidtransCheck($order);
                    $fresh = $payment->fresh();
                    if ($fresh->attempt_status === Payment::ATTEMPT_SETTLED) {
                        $summary['settled']++;
                    } elseif ($expired || in_array($fresh->attempt_status, [Payment::ATTEMPT_EXPIRED, Payment::ATTEMPT_CANCELLED], true)) {
                        $summary['expired_or_cancelled']++;
                    }
                    continue;
                }

                $updated = $this->paymentService->refreshPaymentStatus($payment, 'reconcile');
                if ($updated->attempt_status === Payment::ATTEMPT_SETTLED) {
                    $summary['settled']++;
                } elseif (in_array($updated->attempt_status, [
                    Payment::ATTEMPT_EXPIRED,
                    Payment::ATTEMPT_CANCELLED,
                    Payment::ATTEMPT_DENIED,
                ], true)) {
                    $summary['expired_or_cancelled']++;
                }
            } catch (MidtransException) {
                $summary['failed']++;
            }
        }

        return $summary;
    }
}
