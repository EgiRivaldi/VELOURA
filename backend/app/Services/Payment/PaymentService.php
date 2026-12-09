<?php

namespace App\Services\Payment;

use App\Models\Order;
use App\Models\Payment;
use App\Models\PaymentEvent;
use App\Models\PaymentMethod;
use App\Models\Product;
use App\Models\ProductVariant;
use App\Models\StockAdjustment;
use App\Models\User;
use App\Services\Notification\NotificationService;
use App\Services\Transaction\CheckoutDomainException;
use Carbon\Carbon;
use Carbon\CarbonInterface;
use Illuminate\Database\UniqueConstraintViolationException;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;

class PaymentService
{
    public function __construct(
        private readonly MidtransClient $midtransClient,
    ) {
    }

    /**
     * Buat atau kembalikan QRIS payment attempt aktif untuk pesanan Customer.
     * Menjamin tidak menahan DB row lock selama panggilan HTTP ke Midtrans.
     */
    public function initiateOrGetQrisPayment(
        Order $order,
        ?User $actor = null,
        ?string $idempotencyKey = null
    ): Payment {
        if ($actor !== null && (int) $order->id_user !== (int) $actor->id_user) {
            throw new CheckoutDomainException(
                403,
                'forbidden_order_access',
                'Anda tidak memiliki izin membayar pesanan milik akun lain.'
            );
        }

        // Validasi konfigurasi Sandbox & feature flag sebelum membuat attempt baru
        $this->midtransClient->assertSandboxReady(true);

        // Fase A: Transaksi DB singkat untuk memeriksa attempt aktif atau mencatat attempt 'creating'
        $attemptResult = $this->reserveOrFetchPaymentAttempt($order->id_order, $idempotencyKey);

        /** @var Payment $payment */
        $payment = $attemptResult['payment'];
        $action = $attemptResult['action'];

        if ($action === 'return_existing') {
            return $payment;
        }

        if ($action === 'recover_existing') {
            return $this->refreshPaymentStatus($payment, 'recover');
        }

        // Fase B: Panggilan HTTP eksternal ke Midtrans Core API DI LUAR transaksi database
        $freshOrder = Order::with('user')->findOrFail($order->id_order);
        $now = now();
        $remainingMinutes = $freshOrder->reservation_expires_at !== null
            ? max(1, (int) $now->diffInMinutes($freshOrder->reservation_expires_at, false))
            : (int) config('midtrans.payment_expiry_minutes', 30);
        $expiryDuration = min(
            $remainingMinutes,
            (int) config('midtrans.payment_expiry_minutes', 30)
        );

        $customExpiry = [
            'order_time' => $now->copy()->setTimezone('Asia/Jakarta')->format('Y-m-d H:i:s O'),
            'expiry_duration' => max(1, $expiryDuration),
            'unit' => 'minute',
        ];

        $customerDetails = array_filter([
            'first_name' => $freshOrder->user?->full_name
                ? mb_substr($freshOrder->user->full_name, 0, 50)
                : null,
            'email' => $freshOrder->user?->email ?: null,
        ]);

        try {
            $chargeResp = $this->midtransClient->chargeQris(
                gatewayOrderId: (string) $payment->external_order_id,
                grossAmount: (int) $payment->amount_to_pay,
                acquirer: (string) config('midtrans.acquirer', 'gopay'),
                customExpiry: $customExpiry,
                customerDetails: !empty($customerDetails) ? $customerDetails : null
            );
        } catch (MidtransException $e) {
            // Timeout / gangguan jaringan: tandai unknown & rekonsiliasi, JANGAN langsung buat transaksi baru
            $this->markChargeAmbiguous($payment->id_payment, $e->errorCode, $e->getMessage());

            if ($e->isNetworkOrTimeout) {
                try {
                    return $this->refreshPaymentStatus($payment->fresh(), 'recover');
                } catch (MidtransException) {
                    $fresh = $payment->fresh();
                $fresh->wasRecentlyCreated = true;
                return $fresh;
                }
            }

            throw $e;
        }

        // Fase C: Transaksi DB singkat untuk menyimpan hasil QRIS charge
        return $this->finalizeChargeResponse($payment->id_payment, $chargeResp);
    }

    /**
     * Cek status pembayaran otoritatif melalui GET /v2/{gateway_order_id}/status.
     */
    public function refreshPaymentStatus(Payment $payment, string $source = 'poll'): Payment
    {
        $payment->refresh();

        // Jangan pernah menurunkan status yang sudah final settled
        if ($payment->attempt_status === Payment::ATTEMPT_SETTLED && $payment->inventory_committed_at !== null) {
            return $payment;
        }

        if (empty($payment->external_order_id)) {
            return $payment;
        }

        try {
            $statusResp = $this->midtransClient->getStatus((string) $payment->external_order_id);
        } catch (MidtransException $e) {
            // Kegagalan koneksi TIDAK BOLEH melepaskan stok atau mengubah status menjadi expired/cancelled
            Payment::where('id_payment', $payment->id_payment)->update([
                'last_status_checked_at' => now(),
                'status_check_attempts' => DB::raw('status_check_attempts + 1'),
            ]);
            $this->recordEvent(
                payment: $payment,
                source: $source,
                gatewayStatus: $payment->gateway_status,
                statusCode: (string) $e->httpStatus,
                grossAmount: (string) $payment->amount_to_pay,
                processingStatus: 'network_error',
                notes: $e->errorCode
            );
            throw $e;
        }

        // Tangani HTTP 404 setelah charge timeout secara aman (tidak langsung menganggap tidak ada pada cek pertama)
        if ($statusResp['not_found'] === true) {
            return $this->handleGatewayNotFound($payment->id_payment, $source);
        }

        return $this->applyAuthoritativeGatewayStatus($payment->id_payment, $statusResp['body'], $source);
    }

    /**
     * Verifikasi signature webhook Midtrans menggunakan Signature Secret Key (kontrak 28 Okt 2026+).
     * Menggunakan representasi string asli gross_amount dari payload dan hash_equals().
     */
    public function verifyWebhookSignature(
        string $orderId,
        string $statusCode,
        string $grossAmountRaw,
        string $providedSignature
    ): bool {
        $secretKey = trim((string) config('midtrans.signature_secret_key', ''));
        if ($secretKey === '' || trim($providedSignature) === '') {
            return false;
        }

        $expected = hash('sha512', $orderId . $statusCode . $grossAmountRaw . $secretKey);
        return hash_equals($expected, strtolower(trim($providedSignature)));
    }

    /**
     * Proses webhook notifikasi Midtrans secara aman:
     * 1. Validasi payload & signature (Signature Secret Key).
     * 2. Catat payment_events secara durable & idempotent.
     * 3. Lakukan verifikasi otoritatif server-side melalui GET /v2/{order_id}/status (tidak percaya payload saja).
     *
     * @return array{http_status: int, status: string, message: string}
     */
    public function handleWebhookNotification(array $payload): array
    {
        $orderId = trim((string) ($payload['order_id'] ?? ''));
        $statusCode = trim((string) ($payload['status_code'] ?? ''));
        $grossAmountRaw = is_scalar($payload['gross_amount'] ?? null)
            ? trim((string) $payload['gross_amount'])
            : '';
        $signatureKey = trim((string) ($payload['signature_key'] ?? ''));
        $transactionId = trim((string) ($payload['transaction_id'] ?? ''));
        $transactionStatus = trim((string) ($payload['transaction_status'] ?? ''));

        if ($orderId === '' || $statusCode === '' || $grossAmountRaw === '' || $signatureKey === '') {
            return [
                'http_status' => 422,
                'status' => 'invalid_payload',
                'message' => 'Payload notifikasi Midtrans tidak lengkap.',
            ];
        }

        $signatureValid = $this->verifyWebhookSignature($orderId, $statusCode, $grossAmountRaw, $signatureKey);
        if (!$signatureValid) {
            PaymentEvent::create([
                'source' => 'webhook',
                'gateway_order_id' => $orderId,
                'gateway_transaction_id' => $transactionId !== '' ? $transactionId : null,
                'gateway_status' => $transactionStatus !== '' ? $transactionStatus : null,
                'status_code' => $statusCode,
                'gross_amount' => $grossAmountRaw,
                'signature_valid' => false,
                'processing_status' => 'rejected_invalid_signature',
                'notes' => 'Signature SHA-512 webhook tidak valid.',
                'created_at' => now(),
                'processed_at' => now(),
            ]);

            return [
                'http_status' => 403,
                'status' => 'invalid_signature',
                'message' => 'Signature notifikasi tidak valid.',
            ];
        }

        $payment = Payment::where('external_order_id', $orderId)->first();
        if (!$payment) {
            PaymentEvent::create([
                'source' => 'webhook',
                'gateway_order_id' => $orderId,
                'gateway_transaction_id' => $transactionId !== '' ? $transactionId : null,
                'gateway_status' => $transactionStatus !== '' ? $transactionStatus : null,
                'status_code' => $statusCode,
                'gross_amount' => $grossAmountRaw,
                'signature_valid' => true,
                'processing_status' => 'ignored_unknown_order',
                'notes' => 'Gateway order ID tidak dikenali pada database VELOURA.',
                'created_at' => now(),
                'processed_at' => now(),
            ]);

            return [
                'http_status' => 404,
                'status' => 'unknown_order',
                'message' => 'Transaksi tidak ditemukan.',
            ];
        }

        // Idempotency key webhook untuk mencegah pemrosesan berulang atas event identik
        $eventKey = hash('sha256', implode('|', [
            'webhook',
            $orderId,
            $transactionId,
            $transactionStatus,
            $statusCode,
            $grossAmountRaw,
        ]));

        $existingEvent = PaymentEvent::where('event_key', $eventKey)->first();
        if ($existingEvent && $existingEvent->processing_status === 'processed') {
            return [
                'http_status' => 200,
                'status' => 'duplicate_ignored',
                'message' => 'Notifikasi duplikat telah diproses sebelumnya.',
            ];
        }

        $event = $existingEvent;
        if (!$event) {
            try {
                $event = PaymentEvent::create([
                    'id_payment' => $payment->id_payment,
                    'id_order' => $payment->id_order,
                    'source' => 'webhook',
                    'event_key' => $eventKey,
                    'gateway_order_id' => $orderId,
                    'gateway_transaction_id' => $transactionId !== '' ? $transactionId : null,
                    'gateway_status' => $transactionStatus !== '' ? $transactionStatus : null,
                    'status_code' => $statusCode,
                    'gross_amount' => $grossAmountRaw,
                    'signature_valid' => true,
                    'processing_status' => 'received',
                    'created_at' => now(),
                ]);
            } catch (UniqueConstraintViolationException) {
                return [
                    'http_status' => 200,
                    'status' => 'duplicate_ignored',
                    'message' => 'Notifikasi duplikat terdeteksi.',
                ];
            }
        }

        // JANGAN ubah stok hanya dari payload notifikasi: wajib verifikasi otoritatif ke GET Status API
        try {
            $this->refreshPaymentStatus($payment, 'webhook');
            $event->update([
                'processing_status' => 'processed',
                'processed_at' => now(),
            ]);

            return [
                'http_status' => 200,
                'status' => 'processed',
                'message' => 'Notifikasi diverifikasi dan diproses.',
            ];
        } catch (MidtransException $e) {
            // Biarkan processing_status = 'failed_retryable' dan kembalikan 503 agar Midtrans / rekonsiliasi mencoba ulang
            $event->update([
                'processing_status' => 'failed_retryable',
                'notes' => mb_substr($e->errorCode . ': ' . $e->getMessage(), 0, 500),
            ]);

            return [
                'http_status' => 503,
                'status' => 'retry_required',
                'message' => 'Gagal memverifikasi status transaksi ke Midtrans; perlu percobaan ulang.',
            ];
        }
    }

    /**
     * Pembatalan pesanan yang sudah memiliki payment attempt Midtrans secara aman.
     * Menjamin tidak membatalkan pesanan yang sudah settlement dan tidak melepas stok saat koneksi gagal.
     */
    public function cancelOrderWithMidtransCheck(Order $order, User $actor, string $reason): Order
    {
        if ((int) $order->id_user !== (int) $actor->id_user) {
            throw new CheckoutDomainException(
                403,
                'forbidden_order_access',
                'Anda tidak memiliki izin membatalkan pesanan akun lain.'
            );
        }

        $latestPayment = Payment::where('id_order', $order->id_order)
            ->orderByDesc('id_payment')
            ->first();

        // Jika belum pernah memulai attempt Midtrans eksternal, tidak ada aksi gateway
        if (!$latestPayment) {
            return $order;
        }

        // 1. Cek status otoritatif Midtrans terlebih dahulu
        $refreshed = $this->refreshPaymentStatus($latestPayment, 'cancel');
        $freshOrder = $order->fresh();

        if ($refreshed->attempt_status === Payment::ATTEMPT_SETTLED || $freshOrder->payment_status === Order::PAYMENT_PAID) {
            throw new CheckoutDomainException(
                409,
                'order_already_paid',
                'Pembayaran telah diterima (settlement) sehingga pesanan tidak dapat dibatalkan.'
            );
        }

        // 2. Jika masih pending di Midtrans, kirim POST /v2/{order_id}/cancel lalu verifikasi ulang
        if ($refreshed->attempt_status === Payment::ATTEMPT_PENDING) {
            try {
                $this->midtransClient->cancelTransaction((string) $refreshed->external_order_id);
            } catch (MidtransException) {
                // Jangan menganggap cancel gagal sebagai bukti belum dibayar — wajib cek ulang status!
            }

            $rechecked = $this->refreshPaymentStatus($refreshed, 'cancel');
            if ($rechecked->attempt_status === Payment::ATTEMPT_SETTLED) {
                throw new CheckoutDomainException(
                    409,
                    'order_already_paid',
                    'Pembayaran telah diterima bersamaan dengan permintaan pembatalan.'
                );
            }

            if (!in_array($rechecked->attempt_status, [
                Payment::ATTEMPT_CANCELLED,
                Payment::ATTEMPT_EXPIRED,
                Payment::ATTEMPT_DENIED,
            ], true)) {
                throw new CheckoutDomainException(
                    409,
                    'payment_cancel_unconfirmed',
                    'Status pembatalan pada Midtrans belum terkonfirmasi. Reservasi tetap dipertahankan untuk rekonsiliasi.'
                );
            }
        }

        // Jika attempt belum terminal (mis. unknown), tolak pembatalan sepihak agar stok tidak bocor
        if ($refreshed->isInFlight() && !in_array($refreshed->fresh()->attempt_status, [
            Payment::ATTEMPT_CANCELLED,
            Payment::ATTEMPT_EXPIRED,
            Payment::ATTEMPT_DENIED,
        ], true)) {
            throw new CheckoutDomainException(
                409,
                'payment_reconciliation_pending',
                'Status transaksi pembayaran sedang direkonsiliasi dan belum dapat dibatalkan.'
            );
        }

        return $order->fresh(['items', 'user', 'payment']);
    }

    /**
     * Mengambil gambar QRIS secara aman untuk pemilik pesanan melalui server Laravel (anti-SSRF).
     *
     * @return array{bytes: string, content_type: string}
     */
    public function fetchAuthorizedQrImage(Order $order, User $actor): array
    {
        $isOwner = (int) $order->id_user === (int) $actor->id_user;
        $isStaff = in_array($actor->role, ['admin', 'super_admin'], true);

        if (!$isOwner && !$isStaff) {
            throw new CheckoutDomainException(
                403,
                'forbidden_qr_access',
                'Anda tidak memiliki izin mengakses QRIS pesanan ini.'
            );
        }

        $payment = Payment::where('id_order', $order->id_order)
            ->orderByDesc('id_payment')
            ->first();

        if (!$payment || empty($payment->qr_image_url)) {
            throw new CheckoutDomainException(
                404,
                'qr_not_available',
                'Gambar QRIS belum tersedia untuk pesanan ini.'
            );
        }

        return $this->midtransClient->fetchQrImage((string) $payment->qr_image_url);
    }

    /**
     * Evaluasi dan terapkan expiration aman untuk pesanan yang memiliki attempt Midtrans melewati batas waktu.
     */
    public function expireOrderWithMidtransCheck(Order $order, ?CarbonInterface $now = null): bool
    {
        $refNow = $now ?? now();
        $latestPayment = Payment::where('id_order', $order->id_order)
            ->orderByDesc('id_payment')
            ->first();

        if (!$latestPayment) {
            return false;
        }

        try {
            // 1. Cek status aktual di Midtrans
            $checked = $this->refreshPaymentStatus($latestPayment, 'expire');
            if ($checked->attempt_status === Payment::ATTEMPT_SETTLED) {
                return false; // Sudah settlement dan stok telah di-commit
            }

            // 2. Jika masih pending dan sudah melewati deadline, panggil POST /expire lalu cek status ulang
            if ($checked->attempt_status === Payment::ATTEMPT_PENDING) {
                try {
                    $this->midtransClient->expireTransaction((string) $checked->external_order_id);
                } catch (MidtransException) {
                    // Jangan mengasumsikan gagal expire berarti unpaid — cek ulang status di bawah
                }
                $checked = $this->refreshPaymentStatus($checked, 'expire');
            }

            return $checked->attempt_status === Payment::ATTEMPT_EXPIRED
                || $checked->attempt_status === Payment::ATTEMPT_CANCELLED;
        } catch (MidtransException) {
            // Koneksi Midtrans gagal -> PERTAHANKAN reservasi, JANGAN lepaskan stok!
            return false;
        }
    }

    /**
     * Fase A: Reservasi slot payment attempt unik pada database.
     *
     * @return array{payment: Payment, action: string}
     */
    private function reserveOrFetchPaymentAttempt(int $orderId, ?string $idempotencyKey): array
    {
        try {
            return DB::transaction(function () use ($orderId, $idempotencyKey) {
                $order = Order::where('id_order', $orderId)->lockForUpdate()->first();
                if (!$order) {
                    throw new CheckoutDomainException(404, 'order_not_found', 'Pesanan tidak ditemukan.');
                }

                if ($order->payment_status === Order::PAYMENT_PAID || $order->order_status === Order::STATUS_PAID) {
                    $settled = Payment::where('id_order', $order->id_order)
                        ->orderByDesc('id_payment')
                        ->first();
                    if ($settled) {
                        return ['payment' => $settled, 'action' => 'return_existing'];
                    }
                }

                if ($order->order_status !== Order::STATUS_PENDING_PAYMENT) {
                    throw new CheckoutDomainException(
                        422,
                        'order_not_payable',
                        'Pesanan tidak lagi memenuhi syarat untuk pembayaran.'
                    );
                }

                if ($order->reservation_status !== Order::RESERVATION_RESERVED) {
                    throw new CheckoutDomainException(
                        422,
                        'reservation_not_active',
                        'Reservasi stok pesanan sudah tidak aktif.'
                    );
                }

                if ($order->reservation_expires_at !== null && $order->reservation_expires_at->isPast()) {
                    throw new CheckoutDomainException(
                        422,
                        'reservation_expired',
                        'Batas waktu reservasi pesanan telah berakhir.'
                    );
                }

                // Cek apakah sudah ada attempt aktif / in-flight untuk order ini
                $activeAttempt = Payment::where('id_order', $order->id_order)
                    ->whereNotNull('active_order_lock')
                    ->lockForUpdate()
                    ->first();

                if ($activeAttempt) {
                    if ($activeAttempt->attempt_status === Payment::ATTEMPT_PENDING && !empty($activeAttempt->qr_image_url)) {
                        return ['payment' => $activeAttempt, 'action' => 'return_existing'];
                    }
                    return ['payment' => $activeAttempt, 'action' => 'recover_existing'];
                }

                // Pastikan ada payment_method QRIS aktif
                $qrisMethod = PaymentMethod::where('method_type', 'qris')
                    ->where('is_active', true)
                    ->first();
                if (!$qrisMethod) {
                    $qrisMethod = PaymentMethod::firstOrCreate(
                        ['method_type' => 'qris'],
                        [
                            'method_name' => 'QRIS',
                            'admin_fee' => 0,
                            'logo_url' => 'qris',
                            'is_active' => true,
                        ]
                    );
                }

                $attemptNumber = ((int) Payment::where('id_order', $order->id_order)->max('attempt_number')) + 1;
                $gatewayOrderId = sprintf(
                    'VLRP-%d-A%d-%s',
                    $order->id_order,
                    $attemptNumber,
                    strtoupper(Str::random(6))
                );

                $payment = Payment::create([
                    'id_order' => $order->id_order,
                    'active_order_lock' => $order->id_order,
                    'id_payment_method' => $qrisMethod->id_payment_method,
                    'gateway_provider' => 'midtrans',
                    'gateway_environment' => 'sandbox',
                    'external_order_id' => $gatewayOrderId,
                    'external_transaction_id' => null,
                    'payment_type' => 'qris',
                    'acquirer' => (string) config('midtrans.acquirer', 'gopay'),
                    'payment_code' => $gatewayOrderId,
                    'amount_to_pay' => (int) $order->grand_total,
                    'currency' => 'IDR',
                    'attempt_number' => $attemptNumber,
                    'is_active_attempt' => true,
                    'attempt_status' => Payment::ATTEMPT_CREATING,
                    'payment_status' => Order::PAYMENT_PENDING,
                    'gateway_status' => null,
                    'idempotency_key' => $idempotencyKey ?: ('pay_' . $gatewayOrderId),
                    'reconciliation_status' => Payment::RECONCILE_NONE,
                    'expired_at' => $order->reservation_expires_at ?? now()->addMinutes(
                        (int) config('midtrans.payment_expiry_minutes', 30)
                    ),
                ]);

                return ['payment' => $payment, 'action' => 'charge_new'];
            }, 3);
        } catch (UniqueConstraintViolationException) {
            // Double-click / race condition: kembalikan attempt aktif yang sudah dibuat request lain
            $existing = Payment::where('id_order', $orderId)
                ->whereNotNull('active_order_lock')
                ->firstOrFail();

            return [
                'payment' => $existing,
                'action' => $existing->attempt_status === Payment::ATTEMPT_PENDING
                    ? 'return_existing'
                    : 'recover_existing',
            ];
        }
    }

    private function finalizeChargeResponse(int $paymentId, array $chargeResp): Payment
    {
        $body = $chargeResp['body'];
        $statusCode = (string) ($body['status_code'] ?? $chargeResp['status_code'] ?? '');
        $txStatus = strtolower((string) ($body['transaction_status'] ?? ''));
        $txId = trim((string) ($body['transaction_id'] ?? ''));
        $qrUrl = $this->extractQrActionUrl($body['actions'] ?? []);
        $qrString = isset($body['qr_string']) && is_string($body['qr_string'])
            ? trim($body['qr_string'])
            : null;
        $expiryTime = isset($body['expiry_time']) && is_string($body['expiry_time'])
            ? $this->parseMidtransTime($body['expiry_time'])
            : null;

        // Validasi respons charge QRIS yang sah
        if ($statusCode === '201' && $txStatus === 'pending' && $txId !== '' && $qrUrl !== null) {
            return DB::transaction(function () use ($paymentId, $txId, $qrUrl, $qrString, $expiryTime, $statusCode, $body) {
                $payment = Payment::where('id_payment', $paymentId)->lockForUpdate()->firstOrFail();
                $payment->update([
                    'external_transaction_id' => $txId,
                    'qr_image_url' => $qrUrl,
                    'qr_string' => $qrString,
                    'attempt_status' => Payment::ATTEMPT_PENDING,
                    'payment_status' => Order::PAYMENT_PENDING,
                    'gateway_status' => 'pending',
                    'fraud_status' => isset($body['fraud_status']) ? (string) $body['fraud_status'] : null,
                    'expired_at' => $expiryTime ?? $payment->expired_at,
                    'last_status_checked_at' => now(),
                ]);

                Order::where('id_order', $payment->id_order)->update([
                    'payment_status' => Order::PAYMENT_PENDING,
                ]);

                $this->recordEvent(
                    payment: $payment,
                    source: 'charge',
                    gatewayStatus: 'pending',
                    statusCode: $statusCode,
                    grossAmount: (string) ($body['gross_amount'] ?? $payment->amount_to_pay),
                    processingStatus: 'processed',
                    notes: 'QRIS Midtrans Sandbox berhasil dibuat.'
                );

                $fresh = $payment->fresh();
                $fresh->wasRecentlyCreated = true;
                return $fresh;
            });
        }

        // Jika Midtrans menolak charge dengan 4xx yang jelas (mis. 400/406) -> lepaskan active_order_lock
        $isDefiniteReject = in_array($statusCode, ['400', '406', '411', '412'], true);
        return DB::transaction(function () use ($paymentId, $statusCode, $txStatus, $body, $isDefiniteReject) {
            $payment = Payment::where('id_payment', $paymentId)->lockForUpdate()->firstOrFail();
            $payment->update([
                'attempt_status' => $isDefiniteReject
                    ? Payment::ATTEMPT_DENIED
                    : Payment::ATTEMPT_RECONCILIATION_REQUIRED,
                'gateway_status' => $txStatus !== '' ? $txStatus : 'invalid_response',
                'reconciliation_status' => $isDefiniteReject
                    ? Payment::RECONCILE_NONE
                    : Payment::RECONCILE_REQUIRED,
                'reconciliation_notes' => mb_substr(
                    'Respons charge Midtrans tidak terduga (status_code=' . $statusCode . ').',
                    0,
                    500
                ),
                'active_order_lock' => $isDefiniteReject ? null : $payment->active_order_lock,
                'is_active_attempt' => !$isDefiniteReject,
            ]);

            $this->recordEvent(
                payment: $payment,
                source: 'charge',
                gatewayStatus: $txStatus !== '' ? $txStatus : 'invalid_response',
                statusCode: $statusCode,
                grossAmount: (string) ($body['gross_amount'] ?? $payment->amount_to_pay),
                processingStatus: $isDefiniteReject ? 'rejected' : 'reconciliation_required',
                notes: 'Charge response invalid atau ditolak.'
            );

            throw new MidtransException(
                502,
                'invalid_charge_response',
                'Midtrans mengembalikan respons pembuatan QRIS yang tidak valid.'
            );
        });
    }

    private function markChargeAmbiguous(int $paymentId, string $errorCode, string $message): void
    {
        DB::transaction(function () use ($paymentId, $errorCode, $message) {
            $payment = Payment::where('id_payment', $paymentId)->lockForUpdate()->first();
            if (!$payment) {
                return;
            }
            $payment->update([
                'attempt_status' => Payment::ATTEMPT_UNKNOWN,
                'reconciliation_status' => Payment::RECONCILE_REQUIRED,
                'reconciliation_notes' => mb_substr("Ambiguous charge ({$errorCode}): {$message}", 0, 500),
            ]);
            $this->recordEvent(
                payment: $payment,
                source: 'charge',
                gatewayStatus: 'unknown',
                statusCode: '0',
                grossAmount: (string) $payment->amount_to_pay,
                processingStatus: 'reconciliation_required',
                notes: $errorCode
            );
        });
    }

    private function handleGatewayNotFound(int $paymentId, string $source): Payment
    {
        return DB::transaction(function () use ($paymentId, $source) {
            $payment = Payment::where('id_payment', $paymentId)->lockForUpdate()->firstOrFail();
            $nextChecks = ((int) $payment->status_check_attempts) + 1;

            // HTTP 404 pada cek pertama pasca-timeout TIDAK langsung dianggap tidak ada
            $canSafelyClose = $nextChecks >= 2 && in_array($payment->attempt_status, [
                Payment::ATTEMPT_CREATING,
                Payment::ATTEMPT_UNKNOWN,
            ], true);

            $updates = [
                'last_status_checked_at' => now(),
                'status_check_attempts' => $nextChecks,
            ];

            if ($canSafelyClose) {
                $updates['attempt_status'] = Payment::ATTEMPT_EXPIRED;
                $updates['payment_status'] = Order::PAYMENT_EXPIRED;
                $updates['gateway_status'] = 'not_found_confirmed';
                $updates['active_order_lock'] = null;
                $updates['is_active_attempt'] = false;
                $updates['reconciliation_status'] = Payment::RECONCILE_RESOLVED;
                $updates['reconciliation_notes'] = 'Transaksi tidak terbentuk di Midtrans setelah 2x pemeriksaan status (404).';
            } else {
                $updates['attempt_status'] = Payment::ATTEMPT_UNKNOWN;
                $updates['reconciliation_status'] = Payment::RECONCILE_REQUIRED;
                $updates['reconciliation_notes'] = 'Status 404 dari Midtrans pasca-timeout; menunggu pemeriksaan rekonsiliasi ulang.';
            }

            $payment->update($updates);
            $this->recordEvent(
                payment: $payment,
                source: $source,
                gatewayStatus: '404_not_found',
                statusCode: '404',
                grossAmount: (string) $payment->amount_to_pay,
                processingStatus: $canSafelyClose ? 'closed_not_found' : 'reconciliation_required',
                notes: "404 check #{$nextChecks}"
            );

            return $payment->fresh();
        });
    }

    private function applyAuthoritativeGatewayStatus(int $paymentId, array $body, string $source): Payment
    {
        $payment = Payment::findOrFail($paymentId);

        // Validasi silang identitas, nominal, mata uang, tipe pembayaran, dan merchant ID
        $mismatch = $this->validateGatewayPayloadIntegrity($payment, $body);
        if ($mismatch !== null) {
            return DB::transaction(function () use ($paymentId, $body, $source, $mismatch) {
                $locked = Payment::where('id_payment', $paymentId)->lockForUpdate()->firstOrFail();
                $locked->update([
                    'attempt_status' => Payment::ATTEMPT_RECONCILIATION_REQUIRED,
                    'reconciliation_status' => Payment::RECONCILE_REQUIRED,
                    'reconciliation_notes' => mb_substr($mismatch, 0, 500),
                    'last_status_checked_at' => now(),
                    'status_check_attempts' => ((int) $locked->status_check_attempts) + 1,
                ]);
                $this->recordEvent(
                    payment: $locked,
                    source: $source,
                    gatewayStatus: (string) ($body['transaction_status'] ?? 'unknown'),
                    statusCode: (string) ($body['status_code'] ?? ''),
                    grossAmount: (string) ($body['gross_amount'] ?? ''),
                    processingStatus: 'mismatch_blocked',
                    notes: $mismatch
                );
                return $locked->fresh();
            });
        }

        $txStatus = strtolower(trim((string) ($body['transaction_status'] ?? '')));
        $fraudStatus = isset($body['fraud_status']) ? strtolower(trim((string) $body['fraud_status'])) : null;

        // 1. SETTLEMENT (satu-satunya status sukses sah untuk QRIS)
        if ($txStatus === 'settlement') {
            if ($fraudStatus !== null && $fraudStatus !== '' && $fraudStatus !== 'accept') {
                return $this->markReconciliationRequired(
                    $paymentId,
                    $body,
                    $source,
                    "Fraud status tidak valid untuk settlement QRIS: '{$fraudStatus}'."
                );
            }

            return $this->applyVerifiedSettlement($paymentId, $body, $source);
        }

        // 2. PENDING (bukan paid; jangan pernah menurunkan settled ke pending)
        if ($txStatus === 'pending') {
            return DB::transaction(function () use ($paymentId, $body, $source, $fraudStatus) {
                $locked = Payment::where('id_payment', $paymentId)->lockForUpdate()->firstOrFail();
                if ($locked->attempt_status === Payment::ATTEMPT_SETTLED) {
                    return $locked;
                }

                $txId = trim((string) ($body['transaction_id'] ?? ''));
                $qrUrl = $this->extractQrActionUrl($body['actions'] ?? []);
                $expiryTime = isset($body['expiry_time']) && is_string($body['expiry_time'])
                    ? $this->parseMidtransTime($body['expiry_time'])
                    : null;

                $locked->update([
                    'external_transaction_id' => $txId !== '' ? $txId : $locked->external_transaction_id,
                    'qr_image_url' => $qrUrl ?? $locked->qr_image_url,
                    'attempt_status' => Payment::ATTEMPT_PENDING,
                    'payment_status' => Order::PAYMENT_PENDING,
                    'gateway_status' => 'pending',
                    'fraud_status' => $fraudStatus ?? $locked->fraud_status,
                    'expired_at' => $expiryTime ?? $locked->expired_at,
                    'reconciliation_status' => Payment::RECONCILE_NONE,
                    'last_status_checked_at' => now(),
                    'status_check_attempts' => ((int) $locked->status_check_attempts) + 1,
                ]);

                $this->recordEvent(
                    payment: $locked,
                    source: $source,
                    gatewayStatus: 'pending',
                    statusCode: (string) ($body['status_code'] ?? ''),
                    grossAmount: (string) ($body['gross_amount'] ?? ''),
                    processingStatus: 'processed',
                    notes: 'Status masih pending (belum dibayar).'
                );

                return $locked->fresh();
            });
        }

        // 3. EXPIRE / CANCEL / DENY (status terminal non-paid terverifikasi)
        if (in_array($txStatus, ['expire', 'cancel', 'deny'], true)) {
            return $this->applyVerifiedNonPaidTerminal($paymentId, $txStatus, $body, $source);
        }

        // 4. REFUND / PARTIAL_REFUND (simpan sebagai kondisi finansial terpisah yang perlu peninjauan)
        if (in_array($txStatus, ['refund', 'partial_refund'], true)) {
            return DB::transaction(function () use ($paymentId, $txStatus, $body, $source) {
                $locked = Payment::where('id_payment', $paymentId)->lockForUpdate()->firstOrFail();
                $locked->update([
                    'attempt_status' => Payment::ATTEMPT_REFUND_REVIEW,
                    'gateway_status' => $txStatus,
                    'reconciliation_status' => Payment::RECONCILE_REQUIRED,
                    'reconciliation_notes' => "Status finansial {$txStatus} diterima dari Midtrans; memerlukan peninjauan manual.",
                    'last_status_checked_at' => now(),
                ]);
                $this->recordEvent(
                    payment: $locked,
                    source: $source,
                    gatewayStatus: $txStatus,
                    statusCode: (string) ($body['status_code'] ?? ''),
                    grossAmount: (string) ($body['gross_amount'] ?? ''),
                    processingStatus: 'refund_review',
                    notes: 'Memerlukan peninjauan finansial.'
                );
                return $locked->fresh();
            });
        }

        // 5. Status lain (termasuk capture pada QRIS atau failure tak terduga) -> reconciliation_required
        return $this->markReconciliationRequired(
            $paymentId,
            $body,
            $source,
            "Status transaksi Midtrans '{$txStatus}' tidak valid sebagai settlement QRIS dan memerlukan rekonsiliasi."
        );
    }

    /**
     * ATOMIC STOCK COMMIT: satu-satunya jalur pengurangan stok fisik & pelepasan reservasi pasca-settlement.
     * Dipakai bersama oleh polling, webhook, dan reconciliation command.
     */
    private function applyVerifiedSettlement(int $paymentId, array $body, string $source): Payment
    {
        return DB::transaction(function () use ($paymentId, $body, $source) {
            // Urutan lock konsisten: Payment -> Order -> ProductVariants (id_variant ASC)
            $payment = Payment::where('id_payment', $paymentId)->lockForUpdate()->firstOrFail();
            $order = Order::where('id_order', $payment->id_order)->lockForUpdate()->firstOrFail();

            // Exactly-once guard: sudah pernah commit inventori
            if ($payment->inventory_committed_at !== null || $payment->attempt_status === Payment::ATTEMPT_SETTLED) {
                return $payment;
            }

            $txId = trim((string) ($body['transaction_id'] ?? ''));
            $settlementTime = isset($body['settlement_time']) && is_string($body['settlement_time'])
                ? $this->parseMidtransTime($body['settlement_time'])
                : now();
            $fraudStatus = isset($body['fraud_status']) ? strtolower(trim((string) $body['fraud_status'])) : 'accept';

            // Kasus kritis: settlement sah datang SETELAH reservasi terlepas!
            // JANGAN kurangi stok paksa atau sembunyikan fakta bahwa Customer sudah membayar.
            if ($order->reservation_status !== Order::RESERVATION_RESERVED) {
                $payment->update([
                    'external_transaction_id' => $txId !== '' ? $txId : $payment->external_transaction_id,
                    'payment_status' => Order::PAYMENT_PAID,
                    'gateway_status' => 'settlement',
                    'fraud_status' => $fraudStatus,
                    'attempt_status' => Payment::ATTEMPT_RECONCILIATION_REQUIRED,
                    'paid_at' => $settlementTime ?? now(),
                    'settled_at' => $settlementTime ?? now(),
                    'last_status_checked_at' => now(),
                    'active_order_lock' => null,
                    'is_active_attempt' => false,
                    'reconciliation_status' => Payment::RECONCILE_REQUIRED,
                    'reconciliation_notes' => 'Settlement terverifikasi diterima setelah reservasi stok terlepas; fulfillment diblokir sampai inventori direkonsiliasi.',
                ]);

                $order->update([
                    'payment_status' => Order::PAYMENT_PAID,
                ]);

                $this->recordEvent(
                    payment: $payment,
                    source: $source,
                    gatewayStatus: 'settlement',
                    statusCode: (string) ($body['status_code'] ?? '200'),
                    grossAmount: (string) ($body['gross_amount'] ?? $payment->amount_to_pay),
                    processingStatus: 'late_settlement_reconcile',
                    notes: 'Pembayaran sah tercatat namun reservasi sudah tidak aktif; stok tidak dikurangi paksa.'
                );

                app(NotificationService::class)->notifyReconciliationRequired(
                    $order,
                    'Settlement diterima setelah reservasi stok terlepas.'
                );

                $fresh = $payment->fresh();
                $fresh->wasRecentlyCreated = true;
                return $fresh;
            }

            // Kunci semua varian pada order dengan urutan id_variant ASC
            $order->load('items');
            $variantQtyMap = [];
            $productIds = [];
            foreach ($order->items as $item) {
                if ($item->id_variant === null) {
                    continue;
                }
                $vid = (int) $item->id_variant;
                $variantQtyMap[$vid] = ($variantQtyMap[$vid] ?? 0) + (int) $item->quantity;
                $productIds[(int) $item->id_product] = true;
            }
            ksort($variantQtyMap);

            $lockedVariants = ProductVariant::whereIn('id_variant', array_keys($variantQtyMap))
                ->orderBy('id_variant', 'asc')
                ->lockForUpdate()
                ->get()
                ->keyBy('id_variant');

            // Validasi invariant inventori sebelum mengurangi satu unit pun
            foreach ($variantQtyMap as $vid => $qty) {
                $variant = $lockedVariants->get($vid);
                if (!$variant || (int) $variant->stock < $qty || (int) $variant->reserved_stock < $qty) {
                    throw new \RuntimeException(
                        "Invariant inventori gagal untuk varian #{$vid}: stock/reserved_stock tidak mencukupi untuk commit {$qty}."
                    );
                }
            }

            // Kurangi physical stock DAN reserved_stock tepat satu kali (available stock tetap stabil)
            foreach ($variantQtyMap as $vid => $qty) {
                $variant = $lockedVariants->get($vid);
                $prevStock = (int) $variant->stock;
                $nextStock = $prevStock - $qty;
                $nextReserved = (int) $variant->reserved_stock - $qty;

                $variant->update([
                    'stock' => $nextStock,
                    'reserved_stock' => $nextReserved,
                ]);

                StockAdjustment::create([
                    'id_product' => $variant->id_product,
                    'id_variant' => $variant->id_variant,
                    'adjusted_by' => null,
                    'previous_stock' => $prevStock,
                    'new_stock' => $nextStock,
                    'delta' => -$qty,
                    'reason' => "Penjualan terverifikasi Midtrans QRIS ({$order->invoice_number})",
                    'created_at' => now(),
                ]);
            }

            // Sinkronkan agregat stock pada tabel products
            foreach (array_keys($productIds) as $pid) {
                $prod = Product::find($pid);
                $prod?->syncAggregateStock();
            }

            $committedAt = now();
            $payment->update([
                'external_transaction_id' => $txId !== '' ? $txId : $payment->external_transaction_id,
                'payment_status' => Order::PAYMENT_PAID,
                'gateway_status' => 'settlement',
                'fraud_status' => $fraudStatus,
                'attempt_status' => Payment::ATTEMPT_SETTLED,
                'paid_at' => $settlementTime ?? $committedAt,
                'settled_at' => $settlementTime ?? $committedAt,
                'inventory_committed_at' => $committedAt,
                'last_status_checked_at' => $committedAt,
                'active_order_lock' => null,
                'is_active_attempt' => false,
                'reconciliation_status' => Payment::RECONCILE_NONE,
                'reconciliation_notes' => null,
            ]);

            $order->update([
                'payment_status' => Order::PAYMENT_PAID,
                'order_status' => Order::STATUS_PAID,
                'reservation_status' => Order::RESERVATION_COMMITTED,
            ]);

            $this->recordEvent(
                payment: $payment,
                source: 'stock_commit',
                gatewayStatus: 'settlement',
                statusCode: (string) ($body['status_code'] ?? '200'),
                grossAmount: (string) ($body['gross_amount'] ?? $payment->amount_to_pay),
                processingStatus: 'processed',
                notes: "Settlement terverifikasi via {$source}; stok fisik dan reservasi berhasil di-commit tepat satu kali."
            );

            app(NotificationService::class)->notifyPaymentSettled($order->fresh());

            return $payment->fresh();
        }, 3);
    }

    private function applyVerifiedNonPaidTerminal(
        int $paymentId,
        string $txStatus,
        array $body,
        string $source
    ): Payment {
        return DB::transaction(function () use ($paymentId, $txStatus, $body, $source) {
            $payment = Payment::where('id_payment', $paymentId)->lockForUpdate()->firstOrFail();
            $order = Order::where('id_order', $payment->id_order)->lockForUpdate()->firstOrFail();

            // Jangan pernah menimpa pembayaran yang sudah settled
            if ($payment->attempt_status === Payment::ATTEMPT_SETTLED || $order->payment_status === Order::PAYMENT_PAID) {
                return $payment;
            }

            $attemptStatus = match ($txStatus) {
                'expire' => Payment::ATTEMPT_EXPIRED,
                'cancel' => Payment::ATTEMPT_CANCELLED,
                default => Payment::ATTEMPT_DENIED,
            };

            $paymentStatus = match ($txStatus) {
                'expire' => Order::PAYMENT_EXPIRED,
                'cancel' => Order::PAYMENT_CANCELLED,
                default => 'denied',
            };

            $txId = trim((string) ($body['transaction_id'] ?? ''));
            $payment->update([
                'external_transaction_id' => $txId !== '' ? $txId : $payment->external_transaction_id,
                'attempt_status' => $attemptStatus,
                'payment_status' => $paymentStatus,
                'gateway_status' => $txStatus,
                'active_order_lock' => null,
                'is_active_attempt' => false,
                'last_status_checked_at' => now(),
                'reconciliation_status' => Payment::RECONCILE_NONE,
            ]);

            // Lepaskan reservasi tepat satu kali bila order masih reserved & status final expire/cancel
            if (
                in_array($txStatus, ['expire', 'cancel'], true)
                && $order->reservation_status === Order::RESERVATION_RESERVED
            ) {
                $order->load('items');
                $variantQtyMap = [];
                foreach ($order->items as $item) {
                    if ($item->id_variant !== null) {
                        $vid = (int) $item->id_variant;
                        $variantQtyMap[$vid] = ($variantQtyMap[$vid] ?? 0) + (int) $item->quantity;
                    }
                }
                ksort($variantQtyMap);

                if (!empty($variantQtyMap)) {
                    $lockedVariants = ProductVariant::whereIn('id_variant', array_keys($variantQtyMap))
                        ->orderBy('id_variant', 'asc')
                        ->lockForUpdate()
                        ->get()
                        ->keyBy('id_variant');

                    foreach ($variantQtyMap as $vid => $qty) {
                        $variant = $lockedVariants->get($vid);
                        if ($variant) {
                            $variant->update([
                                'reserved_stock' => max(0, (int) $variant->reserved_stock - $qty),
                            ]);
                        }
                    }
                }

                $order->update([
                    'order_status' => $txStatus === 'expire'
                        ? Order::STATUS_EXPIRED
                        : Order::STATUS_CANCELLED,
                    'payment_status' => $txStatus === 'expire'
                        ? Order::PAYMENT_EXPIRED
                        : Order::PAYMENT_CANCELLED,
                    'reservation_status' => $txStatus === 'expire'
                        ? Order::RESERVATION_EXPIRED
                        : Order::RESERVATION_RELEASED,
                    'expired_at' => $txStatus === 'expire' ? now() : $order->expired_at,
                    'cancelled_at' => $txStatus === 'cancel' ? now() : $order->cancelled_at,
                    'cancel_reason' => $txStatus === 'cancel'
                        ? ($order->cancel_reason ?: 'Dibatalkan melalui verifikasi Midtrans')
                        : $order->cancel_reason,
                ]);

                if ($txStatus === 'expire') {
                    app(NotificationService::class)->notifyOrderExpired($order->fresh());
                } elseif ($txStatus === 'cancel') {
                    app(NotificationService::class)->notifyOrderCancelled($order->fresh());
                }
            }

            $this->recordEvent(
                payment: $payment,
                source: $source,
                gatewayStatus: $txStatus,
                statusCode: (string) ($body['status_code'] ?? ''),
                grossAmount: (string) ($body['gross_amount'] ?? $payment->amount_to_pay),
                processingStatus: 'processed',
                notes: "Status terminal {$txStatus} terverifikasi."
            );

            return $payment->fresh();
        }, 3);
    }

    private function markReconciliationRequired(
        int $paymentId,
        array $body,
        string $source,
        string $reason
    ): Payment {
        return DB::transaction(function () use ($paymentId, $body, $source, $reason) {
            $locked = Payment::where('id_payment', $paymentId)->lockForUpdate()->firstOrFail();
            $locked->update([
                'attempt_status' => Payment::ATTEMPT_RECONCILIATION_REQUIRED,
                'gateway_status' => (string) ($body['transaction_status'] ?? $locked->gateway_status),
                'reconciliation_status' => Payment::RECONCILE_REQUIRED,
                'reconciliation_notes' => mb_substr($reason, 0, 500),
                'last_status_checked_at' => now(),
                'status_check_attempts' => ((int) $locked->status_check_attempts) + 1,
            ]);
            $this->recordEvent(
                payment: $locked,
                source: $source,
                gatewayStatus: (string) ($body['transaction_status'] ?? 'unknown'),
                statusCode: (string) ($body['status_code'] ?? ''),
                grossAmount: (string) ($body['gross_amount'] ?? ''),
                processingStatus: 'reconciliation_required',
                notes: $reason
            );
            return $locked->fresh();
        });
    }

    private function validateGatewayPayloadIntegrity(Payment $payment, array $body): ?string
    {
        $orderId = trim((string) ($body['order_id'] ?? ''));
        if ($orderId !== (string) $payment->external_order_id) {
            return "Ketidakcocokan gateway order_id: diterima '{$orderId}', diharapkan '{$payment->external_order_id}'.";
        }

        $txId = trim((string) ($body['transaction_id'] ?? ''));
        if ($payment->external_transaction_id !== null && $payment->external_transaction_id !== '' && $txId !== '' && $txId !== $payment->external_transaction_id) {
            return 'Ketidakcocokan gateway transaction_id pada respons Midtrans.';
        }

        $configuredMerchant = trim((string) config('midtrans.merchant_id', ''));
        $respMerchant = trim((string) ($body['merchant_id'] ?? ''));
        if ($configuredMerchant !== '' && $respMerchant !== '' && $respMerchant !== $configuredMerchant) {
            return 'Ketidakcocokan merchant_id pada respons Midtrans.';
        }

        $paymentType = strtolower(trim((string) ($body['payment_type'] ?? '')));
        if ($paymentType !== 'qris') {
            return "Tipe pembayaran tidak sesuai: diterima '{$paymentType}', diharapkan 'qris'.";
        }

        $currency = strtoupper(trim((string) ($body['currency'] ?? 'IDR')));
        if ($currency !== 'IDR') {
            return "Mata uang tidak sesuai: diterima '{$currency}', diharapkan 'IDR'.";
        }

        $grossRaw = trim((string) ($body['gross_amount'] ?? ''));
        if ($grossRaw === '' || !is_numeric($grossRaw)) {
            return 'Nominal gross_amount dari Midtrans tidak valid.';
        }

        // Perbandingan integer presisi penuh tanpa galat floating-point (contoh "250000.00" -> 250000)
        if (!preg_match('/^(\d+)(?:\.0+)?$/', $grossRaw, $m)) {
            return "Nominal gross_amount '{$grossRaw}' mengandung pecahan non-rupiah.";
        }
        $grossInt = (int) $m[1];
        if ($grossInt !== (int) $payment->amount_to_pay) {
            return "Ketidakcocokan nominal pembayaran: Midtrans={$grossInt}, Database={$payment->amount_to_pay}.";
        }

        return null;
    }

    private function extractQrActionUrl(mixed $actions): ?string
    {
        if (!is_array($actions)) {
            return null;
        }

        $preferred = null;
        $fallback = null;

        foreach ($actions as $action) {
            if (!is_array($action)) {
                continue;
            }
            $name = strtolower(trim((string) ($action['name'] ?? '')));
            $url = trim((string) ($action['url'] ?? ''));
            if ($url === '' || !str_starts_with($url, 'https://')) {
                continue;
            }
            if ($name === 'generate-qr-code-v2') {
                $preferred = $url;
            } elseif ($name === 'generate-qr-code') {
                $fallback = $url;
            }
        }

        return $preferred ?? $fallback;
    }

    /**
     * Parse timestamp Midtrans Core API sesuai kontrak resmi (GMT+7 / Asia/Jakarta bila tanpa offset)
     * lalu konversi ke UTC sebagai representasi internal konsisten Laravel & database.
     */
    public function parseMidtransTime(string $raw): ?Carbon
    {
        $trimmed = trim($raw);
        if ($trimmed === '') {
            return null;
        }

        try {
            $hasExplicitOffset = (bool) preg_match('/(?:Z|[+-]\d{2}:?\d{2})$/i', $trimmed);
            if ($hasExplicitOffset) {
                return Carbon::parse($trimmed)->utc();
            }

            return Carbon::parse($trimmed, 'Asia/Jakarta')->utc();
        } catch (\Throwable) {
            return null;
        }
    }

    private function recordEvent(
        Payment $payment,
        string $source,
        ?string $gatewayStatus,
        ?string $statusCode,
        ?string $grossAmount,
        string $processingStatus,
        ?string $notes = null
    ): void {
        PaymentEvent::create([
            'id_payment' => $payment->id_payment,
            'id_order' => $payment->id_order,
            'source' => $source,
            'gateway_order_id' => $payment->external_order_id,
            'gateway_transaction_id' => $payment->external_transaction_id,
            'gateway_status' => $gatewayStatus,
            'status_code' => $statusCode,
            'gross_amount' => $grossAmount,
            'processing_status' => mb_substr($processingStatus, 0, 30),
            'notes' => $notes !== null ? mb_substr($notes, 0, 500) : null,
            'created_at' => now(),
            'processed_at' => now(),
        ]);
    }
}
