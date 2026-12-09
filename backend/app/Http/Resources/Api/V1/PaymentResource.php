<?php

namespace App\Http\Resources\Api\V1;

use App\Models\Payment;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class PaymentResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        $hasQr = !empty($this->qr_image_url);
        $isSandbox = ($this->gateway_environment ?? 'sandbox') !== 'production';
        $qrProxyUrl = $hasQr
            ? rtrim($request->getSchemeAndHttpHost(), '/') . "/api/v1/orders/{$this->id_order}/payment/qr"
            : null;

        return [
            'id_payment' => (int) $this->id_payment,
            'id_order' => (int) $this->id_order,
            'gateway_provider' => (string) ($this->gateway_provider ?? 'midtrans'),
            'gateway_environment' => (string) ($this->gateway_environment ?? 'sandbox'),
            'is_sandbox' => $isSandbox,
            'external_order_id' => (string) ($this->external_order_id ?? ''),
            'external_transaction_id' => $this->external_transaction_id,
            'payment_type' => (string) ($this->payment_type ?? 'qris'),
            'acquirer' => (string) ($this->acquirer ?? 'gopay'),
            'amount_to_pay' => (int) $this->amount_to_pay,
            'currency' => (string) ($this->currency ?? 'IDR'),
            'attempt_number' => (int) ($this->attempt_number ?? 1),
            'attempt_status' => (string) ($this->attempt_status ?? Payment::ATTEMPT_CREATING),
            'payment_status' => (string) ($this->payment_status ?? 'unpaid'),
            'gateway_status' => $this->gateway_status,
            'fraud_status' => $this->fraud_status,
            'reconciliation_status' => (string) ($this->reconciliation_status ?? Payment::RECONCILE_NONE),
            'has_qr_image' => $hasQr,
            'qr_proxy_url' => $qrProxyUrl,
            // Khusus Sandbox untuk mempermudah pengujian pada Midtrans QRIS Simulator; selalu null di Production.
            'sandbox_qr_simulator_url' => ($isSandbox && $hasQr) ? (string) $this->qr_image_url : null,
            'expired_at' => $this->expired_at?->copy()->utc()->toIso8601String(),
            'paid_at' => $this->paid_at?->copy()->utc()->toIso8601String(),
            'settled_at' => $this->settled_at?->copy()->utc()->toIso8601String(),
            'last_status_checked_at' => $this->last_status_checked_at?->copy()->utc()->toIso8601String(),
            'inventory_committed_at' => $this->inventory_committed_at?->copy()->utc()->toIso8601String(),
        ];
    }
}
