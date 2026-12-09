<?php

namespace App\Services\Notification;

use App\Models\Notification;
use App\Models\Order;
use App\Models\User;
use Illuminate\Database\UniqueConstraintViolationException;

/**
 * Layanan notifikasi in-app persisten berbasis MariaDB dengan deduplikasi event_key.
 * Tidak pernah menyertakan Pickup Code mentah pada pesan notifikasi.
 */
class NotificationService
{
    public function notifyUser(
        int $userId,
        string $type,
        string $title,
        string $message,
        ?int $relatedOrderId,
        string $eventKey
    ): ?Notification {
        $normalizedKey = mb_substr(trim($eventKey), 0, 100);
        if ($normalizedKey !== '') {
            $existing = Notification::where('event_key', $normalizedKey)->first();
            if ($existing) {
                return $existing;
            }
        }

        try {
            return Notification::create([
                'id_user' => $userId,
                'type' => mb_substr($type, 0, 50),
                'related_order_id' => $relatedOrderId,
                'event_key' => $normalizedKey !== '' ? $normalizedKey : null,
                'title' => mb_substr($title, 0, 100),
                'message' => $message,
                'is_read' => false,
                'read_at' => null,
                'created_at' => now(),
            ]);
        } catch (UniqueConstraintViolationException) {
            return Notification::where('event_key', $normalizedKey)->first();
        }
    }

    public function notifyStaffAdmins(
        string $type,
        string $title,
        string $message,
        ?int $relatedOrderId,
        string $baseEventKey
    ): void {
        $admins = User::whereIn('role', ['admin', 'super_admin'])
            ->where('is_active', true)
            ->get(['id_user']);

        foreach ($admins as $admin) {
            $this->notifyUser(
                userId: (int) $admin->id_user,
                type: $type,
                title: $title,
                message: $message,
                relatedOrderId: $relatedOrderId,
                eventKey: "{$baseEventKey}_u{$admin->id_user}"
            );
        }
    }

    public function notifyOrderCreated(Order $order): void
    {
        $this->notifyUser(
            userId: (int) $order->id_user,
            type: 'order_created',
            title: 'Pesanan Berhasil Dibuat',
            message: "Pesanan {$order->invoice_number} berhasil dibuat. Selesaikan pembayaran QRIS sebelum batas waktu reservasi berakhir.",
            relatedOrderId: (int) $order->id_order,
            eventKey: "order_created_{$order->id_order}"
        );
    }

    public function notifyPaymentSettled(Order $order): void
    {
        $this->notifyUser(
            userId: (int) $order->id_user,
            type: 'payment_verified',
            title: 'Pembayaran QRIS Berhasil',
            message: "Pembayaran untuk pesanan {$order->invoice_number} telah terverifikasi lunas. Pesanan Anda sedang disiapkan oleh toko VELOURA.",
            relatedOrderId: (int) $order->id_order,
            eventKey: "payment_settled_cust_{$order->id_order}"
        );

        $this->notifyStaffAdmins(
            type: 'order_need_prep',
            title: 'Pesanan Baru Siap Disiapkan',
            message: "Pembayaran pesanan {$order->invoice_number} telah terverifikasi. Silakan siapkan barang dan tandai Siap Diambil.",
            relatedOrderId: (int) $order->id_order,
            baseEventKey: "payment_settled_adm_{$order->id_order}"
        );
    }

    public function notifyReconciliationRequired(Order $order, string $reason): void
    {
        $this->notifyStaffAdmins(
            type: 'payment_reconciliation',
            title: 'Pembayaran Memerlukan Rekonsiliasi',
            message: "Pesanan {$order->invoice_number} memerlukan peninjauan rekonsiliasi pembayaran: {$reason}",
            relatedOrderId: (int) $order->id_order,
            baseEventKey: "payment_recon_{$order->id_order}_" . substr(md5($reason), 0, 8)
        );
    }

    public function notifyOrderReadyForPickup(Order $order): void
    {
        // JANGAN menyertakan Pickup Code mentah dalam notifikasi; arahkan ke detail pesanan.
        $this->notifyUser(
            userId: (int) $order->id_user,
            type: 'order_ready',
            title: 'Pesanan Siap Diambil di Toko',
            message: "Pesanan {$order->invoice_number} sudah siap diambil di toko VELOURA. Buka detail pesanan untuk melihat Kode Pengambilan Anda.",
            relatedOrderId: (int) $order->id_order,
            eventKey: "order_ready_{$order->id_order}"
        );
    }

    public function notifyOrderCompleted(Order $order): void
    {
        $this->notifyUser(
            userId: (int) $order->id_user,
            type: 'order_completed',
            title: 'Pesanan Selesai Diambil',
            message: "Terima kasih! Pesanan {$order->invoice_number} telah diserahkan dan selesai diambil di toko VELOURA.",
            relatedOrderId: (int) $order->id_order,
            eventKey: "order_completed_{$order->id_order}"
        );
    }

    public function notifyOrderCancelled(Order $order): void
    {
        $this->notifyUser(
            userId: (int) $order->id_user,
            type: 'order_cancelled',
            title: 'Pesanan Dibatalkan',
            message: "Pesanan {$order->invoice_number} telah dibatalkan dan reservasi stok telah dilepaskan.",
            relatedOrderId: (int) $order->id_order,
            eventKey: "order_cancelled_{$order->id_order}"
        );
    }

    public function notifyOrderExpired(Order $order): void
    {
        $this->notifyUser(
            userId: (int) $order->id_user,
            type: 'order_expired',
            title: 'Pesanan Kedaluwarsa',
            message: "Batas waktu pembayaran untuk pesanan {$order->invoice_number} telah berakhir. Reservasi stok telah dilepaskan.",
            relatedOrderId: (int) $order->id_order,
            eventKey: "order_expired_{$order->id_order}"
        );
    }
}
