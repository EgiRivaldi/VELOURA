<?php

namespace App\Http\Resources\Api\V1;

use App\Models\Order;
use App\Services\Transaction\OrderReservationService;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class OrderResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        $items = $this->relationLoaded('items') ? $this->items : collect();
        $canShowPickupCode = $this->payment_status === Order::PAYMENT_PAID
            && in_array($this->order_status, [Order::STATUS_READY_PICKUP, Order::STATUS_COMPLETED], true);

        $storeInfo = app(OrderReservationService::class)->storeInfoPayload();
        $storeLocation = $storeInfo['is_configured']
            ? ($storeInfo['name'] . ', ' . $storeInfo['address'])
            : $storeInfo['status_message'];

        $paymentGatewayReady = config('midtrans.enabled') === true
            && config('midtrans.is_production') !== true;
        $latestPayment = $this->relationLoaded('payment') ? $this->payment : null;

        return [
            'id_order' => (int) $this->id_order,
            'invoice_number' => (string) $this->invoice_number,
            'id_user' => (int) $this->id_user,
            'customer_name' => $this->relationLoaded('user') ? (string) ($this->user?->full_name ?? '') : '',
            'customer_email' => $this->relationLoaded('user') ? (string) ($this->user?->email ?? '') : '',
            'customer_phone' => $this->relationLoaded('user') ? (string) ($this->user?->phone_number ?? '') : '',
            'subtotal_price' => (int) $this->subtotal_price,
            'discount_total' => (int) ($this->discount_total ?? 0),
            'admin_fee' => (int) ($this->admin_fee ?? 0),
            'grand_total' => (int) $this->grand_total,
            'currency' => 'IDR',
            'payment_method' => 'QRIS',
            'order_status' => (string) $this->order_status,
            'payment_status' => (string) ($this->payment_status ?? Order::PAYMENT_UNPAID),
            'reservation_status' => (string) ($this->reservation_status ?? Order::RESERVATION_RESERVED),
            'reservation_expires_at' => $this->reservation_expires_at?->toIso8601String(),
            'pickup_code' => $canShowPickupCode ? $this->pickup_code : null,
            'handled_by_admin' => $this->handled_by_admin !== null ? (int) $this->handled_by_admin : null,
            'notes' => (string) ($this->notes ?? ''),
            'cancel_reason' => $this->cancel_reason,
            'order_date' => $this->order_date?->toIso8601String(),
            'ready_at' => $this->ready_at?->toIso8601String(),
            'picked_up_at' => $this->picked_up_at?->toIso8601String(),
            'cancelled_at' => $this->cancelled_at?->toIso8601String(),
            'expired_at' => $this->expired_at?->toIso8601String(),
            'store_location' => $storeLocation,
            'store_info' => $storeInfo,
            'payment_gateway_ready' => $paymentGatewayReady,
            'gateway_environment' => $latestPayment?->gateway_environment ?? 'sandbox',
            'is_sandbox' => ($latestPayment?->gateway_environment ?? 'sandbox') !== 'production',
            'payment' => $latestPayment ? (new PaymentResource($latestPayment))->resolve($request) : null,
            'payment_notice' => $paymentGatewayReady
                ? 'Mode Midtrans Sandbox aktif. Gunakan Midtrans Payment Simulator, bukan uang sungguhan.'
                : 'Pesanan tersimpan. Layanan pembayaran QRIS Midtrans Sandbox belum diaktifkan (MIDTRANS_ENABLED=false).',
            'can_cancel' => $this->order_status === Order::STATUS_PENDING_PAYMENT
                && $this->payment_status !== Order::PAYMENT_PAID,
            'items' => $items->map(function ($item) use ($request) {
                $name = $item->product_name_snapshot
                    ?: ($item->relationLoaded('product') ? ($item->product?->product_name ?? 'Produk') : 'Produk');
                $rawImage = $item->product_image_snapshot
                    ?: ($item->relationLoaded('product') ? ($item->product?->image_url ?? '') : '');
                $lineTotal = $item->line_total !== null
                    ? (int) $item->line_total
                    : ((int) $item->price_at_purchase * (int) $item->quantity);

                return [
                    'id_order_item' => (int) $item->id_order_item,
                    'id_order' => (int) $item->id_order,
                    'id_product' => (int) $item->id_product,
                    'id_variant' => $item->id_variant !== null ? (int) $item->id_variant : null,
                    'product_name' => (string) $name,
                    'variant_sku' => (string) ($item->variant_sku_snapshot ?? ''),
                    'selected_size' => (string) $item->selected_size,
                    'selected_color' => (string) $item->selected_color,
                    'quantity' => (int) $item->quantity,
                    'price_at_purchase' => (int) $item->price_at_purchase,
                    'original_price_snapshot' => $item->original_price_snapshot !== null
                        ? (int) $item->original_price_snapshot
                        : null,
                    'line_total' => $lineTotal,
                    'image_url' => ProductResource::resolveImageUrl($rawImage, $request),
                ];
            })->values(),
        ];
    }
}
