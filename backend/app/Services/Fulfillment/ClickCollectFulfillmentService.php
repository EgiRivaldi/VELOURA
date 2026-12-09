<?php

namespace App\Services\Fulfillment;

use App\Models\Order;
use App\Models\OrderFulfillmentEvent;
use App\Models\Payment;
use App\Models\User;
use App\Services\Notification\NotificationService;
use App\Services\Transaction\CheckoutDomainException;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;

/**
 * Orkestrator workflow Click & Collect nyata VELOURA:
 * - Menandai pesanan lunas & inventory-committed menjadi Siap Diambil + menerbitkan Pickup Code aman.
 * - Memvalidasi Pickup Code tanpa langsung menyelesaikan pesanan.
 * - Menyelesaikan penyerahan barang secara atomik, idempoten/anti-race, tanpa mengurangi stok dua kali.
 */
class ClickCollectFulfillmentService
{
    private const CONFIRMATION_TTL_SECONDS = 600; // 10 menit

    public function __construct(
        private readonly PickupCodeService $pickupCodeService,
        private readonly NotificationService $notificationService,
    ) {
    }

    /**
     * Admin Toko / Super Admin menandai pesanan yang sudah paid & inventory-committed menjadi Siap Diambil.
     * Idempoten: request berulang tidak membuat kode baru atau notifikasi ganda.
     */
    public function markReadyForPickup(int $orderId, User $admin): Order
    {
        $this->assertAuthorizedStaff($admin);

        $order = DB::transaction(function () use ($orderId, $admin) {
            $locked = Order::where('id_order', $orderId)->lockForUpdate()->first();
            if (!$locked) {
                throw new CheckoutDomainException(404, 'order_not_found', 'Pesanan tidak ditemukan.');
            }

            // Idempotent guard: sudah siap diambil dengan kode pickup aktif
            if (
                $locked->order_status === Order::STATUS_READY_PICKUP
                && (!empty($locked->pickup_code_hash) || !empty($locked->pickup_code))
            ) {
                return $locked;
            }

            if ($locked->order_status === Order::STATUS_COMPLETED) {
                throw new CheckoutDomainException(
                    409,
                    'order_already_completed',
                    'Pesanan sudah selesai diambil oleh pelanggan.'
                );
            }

            if (!in_array($locked->order_status, [Order::STATUS_PAID, Order::STATUS_PROCESSING], true)) {
                throw new CheckoutDomainException(
                    422,
                    'invalid_order_status_for_ready',
                    'Pesanan hanya dapat ditandai Siap Diambil apabila sudah berstatus Dibayar/Diproses.'
                );
            }

            $this->assertPaymentAndInventoryReadyForFulfillment($locked);

            $generated = $this->pickupCodeService->generateUnique();
            $fromStatus = (string) $locked->order_status;
            $now = now();

            $locked->update([
                'order_status' => Order::STATUS_READY_PICKUP,
                'pickup_code_hash' => $generated['hash'],
                'pickup_code_encrypted' => $generated['encrypted'],
                'pickup_code_issued_at' => $now,
                'ready_at' => $now,
                'prepared_by_admin' => (int) $admin->id_user,
                'handled_by_admin' => (int) $admin->id_user,
            ]);

            OrderFulfillmentEvent::create([
                'id_order' => (int) $locked->id_order,
                'actor_id' => (int) $admin->id_user,
                'actor_role' => (string) $admin->role,
                'action' => 'ready_for_pickup',
                'from_status' => $fromStatus,
                'to_status' => Order::STATUS_READY_PICKUP,
                'notes' => 'Pesanan disiapkan oleh staf toko dan Pickup Code unik diterbitkan.',
                'created_at' => $now,
            ]);

            return $locked->fresh();
        }, 3);

        // Notifikasi deduplikasi berbasis event_key (tidak menyertakan kode mentah)
        $this->notificationService->notifyOrderReadyForPickup($order);

        return $order->load(['items', 'user', 'payment', 'preparedByAdmin', 'handedOverByAdmin', 'admin']);
    }

    /**
     * Memvalidasi Pickup Code yang ditunjukkan pelanggan kepada Admin Toko.
     * Validasi SAJA tidak pernah menyelesaikan pesanan; menghasilkan confirmation_token untuk tahap konfirmasi.
     *
     * @return array{order: Order, confirmation_token: string, validated_at: string}
     */
    public function validatePickupCode(string $rawCode, User $admin): array
    {
        $this->assertAuthorizedStaff($admin);

        $normalized = $this->pickupCodeService->normalize($rawCode);
        if (!$this->pickupCodeService->isValidFormat($normalized)) {
            throw new CheckoutDomainException(
                422,
                'invalid_pickup_code_format',
                'Format kode pengambilan tidak valid. Gunakan format seperti VLR-7K4P9Q.'
            );
        }

        $hash = $this->pickupCodeService->hash($normalized);

        $order = Order::with(['items', 'user', 'payment'])
            ->where('pickup_code_hash', $hash)
            ->first();

        // Dukungan kode historis TWL lama yang belum memiliki pickup_code_hash
        if (!$order) {
            $order = Order::with(['items', 'user', 'payment'])
                ->whereNull('pickup_code_hash')
                ->where('pickup_code', $normalized)
                ->first();
        }

        if (!$order) {
            throw new CheckoutDomainException(
                404,
                'pickup_code_not_found',
                'Kode pengambilan tidak ditemukan atau tidak valid.'
            );
        }

        if ($order->order_status === Order::STATUS_COMPLETED || $order->pickup_code_redeemed_at !== null) {
            throw new CheckoutDomainException(
                409,
                'pickup_code_already_used',
                'Kode pengambilan ini sudah pernah digunakan dan pesanan telah selesai.'
            );
        }

        if ($order->order_status !== Order::STATUS_READY_PICKUP) {
            throw new CheckoutDomainException(
                422,
                'order_not_ready_for_pickup',
                'Pesanan belum berstatus Siap Diambil sehingga kode belum dapat digunakan.'
            );
        }

        $this->assertPaymentAndInventoryReadyForFulfillment($order);

        $confirmationToken = Str::random(48);
        $cacheKey = $this->confirmationCacheKey($confirmationToken);
        Cache::put($cacheKey, [
            'id_order' => (int) $order->id_order,
            'code_hash' => $hash,
            'admin_id' => (int) $admin->id_user,
        ], self::CONFIRMATION_TTL_SECONDS);

        OrderFulfillmentEvent::create([
            'id_order' => (int) $order->id_order,
            'actor_id' => (int) $admin->id_user,
            'actor_role' => (string) $admin->role,
            'action' => 'pickup_code_validated',
            'from_status' => (string) $order->order_status,
            'to_status' => (string) $order->order_status,
            'notes' => 'Kode pengambilan diverifikasi; menunggu konfirmasi penyerahan barang.',
            'created_at' => now(),
        ]);

        return [
            'order' => $order,
            'confirmation_token' => $confirmationToken,
            'validated_at' => now()->utc()->toIso8601String(),
        ];
    }

    /**
     * Konfirmasi penyerahan barang secara atomik setelah Admin memvalidasi Pickup Code.
     * Menjamin:
     * - Concurrency safety dengan lockForUpdate()
     * - Kode hanya dapat dipakai 1x & hanya untuk pesanan miliknya
     * - Stok fisik dan reserved_stock TIDAK berubah lagi (sudah di-commit saat settlement)
     * - Payment status TIDAK diubah oleh proses pickup
     */
    public function completePickupHandover(
        int $orderId,
        string $rawCode,
        string $confirmationToken,
        User $admin
    ): Order {
        $this->assertAuthorizedStaff($admin);

        $normalized = $this->pickupCodeService->normalize($rawCode);
        if (!$this->pickupCodeService->isValidFormat($normalized)) {
            throw new CheckoutDomainException(
                422,
                'invalid_pickup_code_format',
                'Format kode pengambilan tidak valid.'
            );
        }

        $cacheKey = $this->confirmationCacheKey(trim($confirmationToken));
        $proof = Cache::get($cacheKey);
        $expectedHash = $this->pickupCodeService->hash($normalized);

        if (
            !is_array($proof)
            || (int) ($proof['id_order'] ?? 0) !== $orderId
            || !hash_equals((string) ($proof['code_hash'] ?? ''), $expectedHash)
            || (int) ($proof['admin_id'] ?? 0) !== (int) $admin->id_user
        ) {
            throw new CheckoutDomainException(
                422,
                'invalid_pickup_confirmation',
                'Bukti validasi kode pengambilan tidak valid atau telah kedaluwarsa. Silakan validasi kode terlebih dahulu.'
            );
        }

        $completedOrder = DB::transaction(function () use ($orderId, $normalized, $admin, $cacheKey) {
            $locked = Order::where('id_order', $orderId)->lockForUpdate()->first();
            if (!$locked) {
                throw new CheckoutDomainException(404, 'order_not_found', 'Pesanan tidak ditemukan.');
            }

            // Concurrency / replay guard: pesanan sudah selesai atau kode sudah ditebus
            if ($locked->order_status === Order::STATUS_COMPLETED || $locked->pickup_code_redeemed_at !== null) {
                throw new CheckoutDomainException(
                    409,
                    'pickup_code_already_used',
                    'Kode pengambilan sudah digunakan dan pesanan telah selesai diserahkan.'
                );
            }

            if ($locked->order_status !== Order::STATUS_READY_PICKUP) {
                throw new CheckoutDomainException(
                    422,
                    'order_not_ready_for_pickup',
                    'Pesanan tidak berada pada status Siap Diambil.'
                );
            }

            if (!$this->pickupCodeService->matchesOrder($locked, $normalized)) {
                throw new CheckoutDomainException(
                    422,
                    'pickup_code_order_mismatch',
                    'Kode pengambilan tidak cocok dengan pesanan yang dipilih.'
                );
            }

            $this->assertPaymentAndInventoryReadyForFulfillment($locked);

            $now = now();
            $fromStatus = (string) $locked->order_status;

            $locked->update([
                'order_status' => Order::STATUS_COMPLETED,
                'pickup_code_redeemed_at' => $now,
                'picked_up_at' => $now,
                'handed_over_by_admin' => (int) $admin->id_user,
                'handled_by_admin' => (int) $admin->id_user,
            ]);

            OrderFulfillmentEvent::create([
                'id_order' => (int) $locked->id_order,
                'actor_id' => (int) $admin->id_user,
                'actor_role' => (string) $admin->role,
                'action' => 'pickup_completed',
                'from_status' => $fromStatus,
                'to_status' => Order::STATUS_COMPLETED,
                'notes' => 'Barang diserahkan kepada pelanggan; kode pengambilan ditandai telah digunakan.',
                'created_at' => $now,
            ]);

            Cache::forget($cacheKey);

            return $locked->fresh();
        }, 3);

        $this->notificationService->notifyOrderCompleted($completedOrder);

        return $completedOrder->load(['items', 'user', 'payment', 'preparedByAdmin', 'handedOverByAdmin', 'admin']);
    }

    private function assertAuthorizedStaff(User $admin): void
    {
        if (!$admin->is_active || !in_array($admin->role, ['admin', 'super_admin'], true)) {
            throw new CheckoutDomainException(
                403,
                'forbidden_fulfillment_action',
                'Hanya Admin Toko atau Super Admin aktif yang diizinkan mengelola pengambilan pesanan.'
            );
        }
    }

    private function assertPaymentAndInventoryReadyForFulfillment(Order $order): void
    {
        if ($order->payment_status !== Order::PAYMENT_PAID) {
            throw new CheckoutDomainException(
                422,
                'payment_not_paid',
                'Fulfillment ditolak: pembayaran pesanan belum berstatus lunas (paid).'
            );
        }

        if ($order->reservation_status !== Order::RESERVATION_COMMITTED) {
            throw new CheckoutDomainException(
                422,
                'inventory_not_committed',
                'Fulfillment ditolak: reservasi inventori pesanan belum terkonfirmasi (committed).'
            );
        }

        $payment = Payment::where('id_order', $order->id_order)
            ->orderByDesc('id_payment')
            ->first();

        if (
            !$payment
            || $payment->attempt_status !== Payment::ATTEMPT_SETTLED
            || $payment->inventory_committed_at === null
        ) {
            throw new CheckoutDomainException(
                422,
                'payment_settlement_unverified',
                'Fulfillment ditolak: settlement pembayaran dan commit stok belum terverifikasi.'
            );
        }

        if ($payment->reconciliation_status === Payment::RECONCILE_REQUIRED) {
            throw new CheckoutDomainException(
                422,
                'reconciliation_blocks_fulfillment',
                'Fulfillment diblokir karena terdapat masalah rekonsiliasi pembayaran yang belum diselesaikan.'
            );
        }
    }

    private function confirmationCacheKey(string $token): string
    {
        return 'veloura:pickup_confirm:' . hash('sha256', $token);
    }
}
