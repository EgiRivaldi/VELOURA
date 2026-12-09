<?php

namespace App\Services\Transaction;

use App\Models\Cart;
use App\Models\Order;
use App\Models\OrderItem;
use App\Models\Payment;
use App\Models\PaymentMethod;
use App\Models\ProductVariant;
use App\Models\User;
use App\Services\Notification\NotificationService;
use App\Services\Payment\MidtransException;
use App\Services\Payment\PaymentService;
use Carbon\CarbonInterface;
use Illuminate\Database\UniqueConstraintViolationException;
use Illuminate\Support\Collection;
use Illuminate\Support\Facades\DB;

class OrderReservationService
{
    public function __construct(
        private readonly InvoiceNumberGenerator $invoiceGenerator,
    ) {
    }

    /**
     * Ringkasan & validasi checkout sisi server tanpa mengubah stok/keranjang.
     */
    public function previewCheckout(User $user, ?array $cartItemIds = null): array
    {
        $cartItems = $this->loadOwnedCartItems($user, $cartItemIds);
        if ($cartItems->isEmpty()) {
            throw new CheckoutDomainException(
                422,
                'cart_empty',
                'Keranjang belanja kosong atau tidak ada item yang dipilih untuk checkout.'
            );
        }

        $variantTotals = $this->aggregateVariantQuantities($cartItems);
        $itemsPreview = [];
        $warnings = [];
        $subtotal = 0;
        $discountTotal = 0;
        $hasPriceChange = false;
        $canCheckout = true;

        foreach ($cartItems as $cart) {
            $product = $cart->product;
            $variant = $cart->variant;
            $qty = (int) $cart->quantity;

            $itemIssues = [];
            if (!$product || !$product->is_available) {
                $itemIssues[] = 'Produk sudah dinonaktifkan dan tidak tersedia untuk checkout.';
                $canCheckout = false;
            }
            if (!$variant || !$variant->is_active) {
                $itemIssues[] = 'Varian produk sudah tidak aktif.';
                $canCheckout = false;
            }

            $availableStock = $variant ? (int) $variant->available_stock : 0;
            $requestedForVariant = $variant ? ($variantTotals[$variant->id_variant] ?? $qty) : $qty;
            if ($variant && $requestedForVariant > $availableStock) {
                $itemIssues[] = "Stok tersedia ({$availableStock}) tidak mencukupi untuk jumlah yang dipilih ({$requestedForVariant}).";
                $canCheckout = false;
            }

            $unitPrice = $product ? (int) $product->price : 0;
            $originalPrice = ($product && $product->original_price !== null && $product->original_price > $unitPrice)
                ? (int) $product->original_price
                : null;
            $priceChanged = $cart->unit_price_snapshot !== null && (int) $cart->unit_price_snapshot !== $unitPrice;
            if ($priceChanged) {
                $hasPriceChange = true;
                $warnings[] = "Harga '{$product?->product_name}' berubah dari Rp "
                    . number_format((int) $cart->unit_price_snapshot, 0, ',', '.')
                    . ' menjadi Rp ' . number_format($unitPrice, 0, ',', '.') . '.';
            }

            $lineTotal = $unitPrice * $qty;
            $subtotal += $lineTotal;
            if ($originalPrice !== null) {
                $discountTotal += ($originalPrice - $unitPrice) * $qty;
            }

            $itemsPreview[] = [
                'id_cart' => (int) $cart->id_cart,
                'id_product' => (int) $cart->id_product,
                'id_variant' => $cart->id_variant !== null ? (int) $cart->id_variant : null,
                'product_name' => (string) ($product?->product_name ?? 'Produk tidak tersedia'),
                'category_name' => (string) ($product?->category?->category_name ?? ''),
                'image_url' => (string) ($product?->image_url ?? ''),
                'sku' => (string) ($variant?->sku ?? ''),
                'selected_size' => (string) $cart->selected_size,
                'selected_color' => (string) $cart->selected_color,
                'quantity' => $qty,
                'unit_price' => $unitPrice,
                'original_price' => $originalPrice,
                'previous_unit_price' => $cart->unit_price_snapshot !== null ? (int) $cart->unit_price_snapshot : null,
                'price_changed' => $priceChanged,
                'line_total' => $lineTotal,
                'available_stock' => $availableStock,
                'is_available' => empty($itemIssues),
                'issues' => $itemIssues,
            ];
        }

        // Phase 4: QRIS adalah satu-satunya metode pembayaran, admin_fee = 0 (tidak membebankan Rp750 dummy)
        $adminFee = 0;
        $grandTotal = $subtotal;

        return [
            'can_checkout' => $canCheckout,
            'has_price_change' => $hasPriceChange,
            'warnings' => $warnings,
            'currency' => 'IDR',
            'payment_method' => 'qris',
            'payment_method_label' => 'QRIS',
            'payment_gateway_ready' => (bool) config('veloura.payment_gateway.qris_enabled', false),
            'reservation_expiration_minutes' => (int) config('veloura.reservation_expiration_minutes', 30),
            'subtotal_price' => $subtotal,
            'discount_total' => $discountTotal,
            'admin_fee' => $adminFee,
            'grand_total' => $grandTotal,
            'store_info' => $this->storeInfoPayload(),
            'items' => $itemsPreview,
        ];
    }

    /**
     * Eksekusi checkout atomik: validasi ownership, stok, harga, idempotency,
     * buat invoice VLR unik, simpan order & snapshot item, reservasi stok, bersihkan keranjang.
     *
     * @return array{order: Order, replayed: bool}
     */
    public function checkout(User $user, array $payload, string $idempotencyKey): array
    {
        $cleanKey = trim($idempotencyKey);
        if ($cleanKey === '' || strlen($cleanKey) > 100) {
            throw new CheckoutDomainException(
                422,
                'invalid_idempotency_key',
                'Header X-Idempotency-Key wajib disertakan (1-100 karakter) untuk keamanan checkout.'
            );
        }

        $paymentMethodCode = strtolower(trim((string) ($payload['payment_method'] ?? 'qris')));
        if ($paymentMethodCode !== 'qris') {
            throw new CheckoutDomainException(
                422,
                'invalid_payment_method',
                'Metode pembayaran tidak didukung. Transaksi baru VELOURA hanya menerima QRIS.'
            );
        }

        // Validasi metode pembayaran QRIS aktif di tabel payment_methods jika tabel memiliki data
        $inactiveQrisOnly = PaymentMethod::where('method_type', 'qris')->exists()
            && !PaymentMethod::where('method_type', 'qris')->where('is_active', true)->exists();
        if ($inactiveQrisOnly) {
            throw new CheckoutDomainException(
                422,
                'payment_method_inactive',
                'Metode pembayaran QRIS sedang dinonaktifkan.'
            );
        }

        $cartItemIds = isset($payload['cart_item_ids']) && is_array($payload['cart_item_ids'])
            ? array_values(array_unique(array_map('intval', $payload['cart_item_ids'])))
            : null;
        $notes = trim((string) ($payload['notes'] ?? ''));
        $expectedGrandTotal = array_key_exists('expected_grand_total', $payload) && $payload['expected_grand_total'] !== null
            ? (int) $payload['expected_grand_total']
            : null;

        // Hitung fingerprint deterministik murni dari payload request agar retry pasca-keranjang-dihapus tetap identik
        $fingerprint = $this->buildCheckoutFingerprint(
            $user->id_user,
            $cartItemIds,
            $paymentMethodCode,
            $notes,
            $expectedGrandTotal
        );

        try {
            $result = DB::transaction(function () use (
                $user,
                $cleanKey,
                $fingerprint,
                $cartItemIds,
                $notes,
                $expectedGrandTotal
            ) {
                // 1. Cek idempotency (tanpa gap-lock; unique constraint menangani race)
                $existingOrder = Order::where('id_user', $user->id_user)
                    ->where('idempotency_key', $cleanKey)
                    ->first();

                if ($existingOrder) {
                    if ($existingOrder->idempotency_fingerprint === $fingerprint) {
                        $existingOrder->load(['items', 'user', 'payment']);
                        return ['order' => $existingOrder, 'replayed' => true];
                    }

                    throw new CheckoutDomainException(
                        409,
                        'idempotency_conflict',
                        'Idempotency key sudah digunakan untuk isi transaksi checkout yang berbeda.'
                    );
                }

                // 2. Muat item keranjang milik Customer (tanpa S-lock ke parent variant sebelum X-lock varian)
                $cartItems = $this->loadOwnedCartItems($user, $cartItemIds, false);
                if ($cartItems->isEmpty()) {
                    throw new CheckoutDomainException(
                        422,
                        'cart_empty',
                        'Keranjang belanja kosong atau tidak ada item yang dipilih.'
                    );
                }

                // 3. Kunci semua product_variants terlebih dahulu (urutan ID ascending mencegah deadlock)
                $variantIds = $cartItems->pluck('id_variant')
                    ->filter(fn ($id) => $id !== null)
                    ->map(fn ($id) => (int) $id)
                    ->unique()
                    ->sort()
                    ->values()
                    ->all();

                if (count($variantIds) === 0 || $cartItems->contains(fn (Cart $c) => $c->id_variant === null)) {
                    throw new CheckoutDomainException(
                        422,
                        'invalid_variant',
                        'Setiap item keranjang wajib memiliki varian produk yang valid.'
                    );
                }

                $lockedVariants = ProductVariant::whereIn('id_variant', $variantIds)
                    ->orderBy('id_variant', 'asc')
                    ->lockForUpdate()
                    ->get()
                    ->keyBy('id_variant');

                // 4. Gabungkan total quantity per varian sebelum validasi stok
                $variantQuantities = $this->aggregateVariantQuantities($cartItems);

                foreach ($variantQuantities as $variantId => $totalQty) {
                    $variant = $lockedVariants->get($variantId);
                    if (!$variant || !$variant->is_active) {
                        throw new CheckoutDomainException(
                            422,
                            'variant_inactive',
                            'Salah satu varian produk di keranjang sudah tidak aktif.'
                        );
                    }

                    $availableStock = (int) $variant->stock - (int) $variant->reserved_stock;
                    if ($totalQty <= 0) {
                        throw new CheckoutDomainException(
                            422,
                            'invalid_quantity',
                            'Jumlah pembelian harus berupa bilangan bulat positif.'
                        );
                    }
                    if ($availableStock < $totalQty) {
                        throw new CheckoutDomainException(
                            422,
                            'insufficient_stock',
                            "Stok varian {$variant->color} / {$variant->size} tidak mencukupi (tersedia {$availableStock}, diminta {$totalQty}).",
                            [
                                'id_variant' => $variantId,
                                'available_stock' => max(0, $availableStock),
                                'requested_quantity' => $totalQty,
                            ]
                        );
                    }
                }

                // 5. Validasi produk aktif & hitung total nominal murni di server
                $subtotal = 0;
                $discountTotal = 0;
                $preparedItems = [];

                foreach ($cartItems as $cart) {
                    $product = $cart->product;
                    $variant = $lockedVariants->get((int) $cart->id_variant);

                    if (!$product || !$product->is_available) {
                        throw new CheckoutDomainException(
                            422,
                            'product_inactive',
                            'Salah satu produk di keranjang sudah dinonaktifkan dan tidak dapat di-checkout.'
                        );
                    }

                    $qty = (int) $cart->quantity;
                    $unitPrice = (int) $product->price;
                    $originalPrice = ($product->original_price !== null && $product->original_price > $unitPrice)
                        ? (int) $product->original_price
                        : null;
                    $lineTotal = $unitPrice * $qty;

                    $subtotal += $lineTotal;
                    if ($originalPrice !== null) {
                        $discountTotal += ($originalPrice - $unitPrice) * $qty;
                    }

                    $preparedItems[] = [
                        'id_product' => (int) $product->id_product,
                        'id_variant' => (int) $variant->id_variant,
                        'product_name_snapshot' => (string) $product->product_name,
                        'product_image_snapshot' => (string) ($product->image_url ?? ''),
                        'variant_sku_snapshot' => (string) $variant->sku,
                        'selected_size' => (string) $variant->size,
                        'selected_color' => (string) $variant->color,
                        'quantity' => $qty,
                        'price_at_purchase' => $unitPrice,
                        'original_price_snapshot' => $originalPrice,
                        'line_total' => $lineTotal,
                    ];
                }

                $adminFee = 0;
                $grandTotal = $subtotal;

                // 6. Validasi perubahan harga jika client mengirim expected_grand_total
                if ($expectedGrandTotal !== null && $expectedGrandTotal !== $grandTotal) {
                    throw new CheckoutDomainException(
                        409,
                        'price_changed',
                        'Harga produk telah berubah sejak Anda membuka halaman checkout. Silakan tinjau ulang total terbaru.',
                        [
                            'expected_grand_total' => $expectedGrandTotal,
                            'latest_subtotal' => $subtotal,
                            'latest_grand_total' => $grandTotal,
                        ]
                    );
                }

                // 7. Buat nomor invoice unik VLR secara atomik
                $now = now();
                $invoiceNumber = $this->invoiceGenerator->nextForDate($now);
                $expirationMinutes = max(1, (int) config('veloura.reservation_expiration_minutes', 30));
                $expiresAt = $now->copy()->addMinutes($expirationMinutes);

                // 8. Simpan Order & OrderItems dengan snapshot permanen
                $order = Order::create([
                    'invoice_number' => $invoiceNumber,
                    'id_user' => $user->id_user,
                    'subtotal_price' => $subtotal,
                    'discount_total' => $discountTotal,
                    'admin_fee' => $adminFee,
                    'grand_total' => $grandTotal,
                    'pickup_code' => null,
                    'order_status' => Order::STATUS_PENDING_PAYMENT,
                    'payment_status' => Order::PAYMENT_UNPAID,
                    'reservation_status' => Order::RESERVATION_RESERVED,
                    'reservation_expires_at' => $expiresAt,
                    'handled_by_admin' => null,
                    'order_date' => $now,
                    'notes' => $notes !== '' ? mb_substr($notes, 0, 255) : null,
                    'idempotency_key' => $cleanKey,
                    'idempotency_fingerprint' => $fingerprint,
                ]);

                foreach ($preparedItems as $itemData) {
                    OrderItem::create(array_merge(['id_order' => $order->id_order], $itemData));
                }

                // 9. Tambahkan reserved_stock (physical stock TIDAK dikurangi saat checkout)
                foreach ($variantQuantities as $variantId => $totalQty) {
                    $variant = $lockedVariants->get($variantId);
                    $nextReserved = (int) $variant->reserved_stock + $totalQty;
                    if ($nextReserved > (int) $variant->stock) {
                        throw new CheckoutDomainException(
                            422,
                            'insufficient_stock',
                            'Reservasi stok melebihi stok fisik tersedia.'
                        );
                    }
                    $variant->update(['reserved_stock' => $nextReserved]);
                }

                // 10. Hapus item keranjang yang telah diproses
                Cart::where('id_user', $user->id_user)
                    ->whereIn('id_cart', $cartItems->pluck('id_cart')->all())
                    ->delete();

                $order->load(['items', 'user', 'payment']);
                return ['order' => $order, 'replayed' => false];
            }, 3);

            if ($result['replayed'] === false) {
                app(NotificationService::class)->notifyOrderCreated($result['order']);
            }

            return $result;
        } catch (UniqueConstraintViolationException) {
            // Tangani race condition duplikasi idempotency_key secara aman
            $existing = Order::where('id_user', $user->id_user)
                ->where('idempotency_key', $cleanKey)
                ->with(['items', 'user', 'payment'])
                ->first();

            if ($existing && $existing->idempotency_fingerprint === $fingerprint) {
                return ['order' => $existing, 'replayed' => true];
            }

            throw new CheckoutDomainException(
                409,
                'idempotency_conflict',
                'Idempotency key sudah digunakan oleh permintaan checkout lain.'
            );
        }
    }

    /**
     * Pembatalan pesanan oleh Customer (idempotent, melepaskan reserved_stock tepat satu kali).
     *
     * @return array{order: Order, already_cancelled: bool}
     */
    public function cancelOrder(int $orderId, User $actor, string $reason = 'Dibatalkan oleh pelanggan'): array
    {
        // Jika pesanan sudah memiliki payment attempt Midtrans, wajib verifikasi & batalkan lewat gateway terlebih dahulu
        $preOrder = Order::find($orderId);
        if (!$preOrder) {
            throw new CheckoutDomainException(404, 'order_not_found', 'Pesanan tidak ditemukan.');
        }
        if ((int) $preOrder->id_user !== (int) $actor->id_user) {
            throw new CheckoutDomainException(
                403,
                'forbidden_order_access',
                'Anda tidak memiliki akses untuk membatalkan pesanan milik akun lain.'
            );
        }

        $hasExternalPayment = Payment::where('id_order', $orderId)->exists();
        if ($hasExternalPayment && $preOrder->order_status === Order::STATUS_PENDING_PAYMENT) {
            try {
                app(PaymentService::class)->cancelOrderWithMidtransCheck($preOrder, $actor, $reason);
            } catch (MidtransException $e) {
                throw new CheckoutDomainException(
                    $e->httpStatus,
                    $e->errorCode,
                    'Tidak dapat memverifikasi atau membatalkan transaksi pada Midtrans. Reservasi tetap dipertahankan demi keamanan.'
                );
            }
        }

        $cancelResult = DB::transaction(function () use ($orderId, $actor, $reason) {
            $order = Order::where('id_order', $orderId)
                ->lockForUpdate()
                ->first();

            if (!$order) {
                throw new CheckoutDomainException(404, 'order_not_found', 'Pesanan tidak ditemukan.');
            }

            if ((int) $order->id_user !== (int) $actor->id_user) {
                throw new CheckoutDomainException(
                    403,
                    'forbidden_order_access',
                    'Anda tidak memiliki akses untuk membatalkan pesanan milik akun lain.'
                );
            }

            // Idempotent replay: jika sudah dibatalkan, jangan lepas reservasi lagi
            if ($order->order_status === Order::STATUS_CANCELLED) {
                $order->load(['items', 'user', 'payment']);
                return ['order' => $order, 'already_cancelled' => true];
            }

            if (
                $order->payment_status === Order::PAYMENT_PAID
                || $order->order_status !== Order::STATUS_PENDING_PAYMENT
            ) {
                throw new CheckoutDomainException(
                    422,
                    'cannot_cancel_order',
                    'Pesanan dengan status saat ini tidak dapat dibatalkan secara langsung.'
                );
            }

            $order->load('items');
            if ($order->reservation_status === Order::RESERVATION_RESERVED) {
                $this->releaseOrderVariantReservations($order->items);
            }

            $order->update([
                'order_status' => Order::STATUS_CANCELLED,
                'payment_status' => Order::PAYMENT_CANCELLED,
                'reservation_status' => Order::RESERVATION_RELEASED,
                'cancel_reason' => mb_substr(trim($reason) !== '' ? trim($reason) : 'Dibatalkan oleh pelanggan', 0, 255),
                'cancelled_at' => now(),
            ]);

            $order->refresh()->load(['items', 'user', 'payment']);
            return ['order' => $order, 'already_cancelled' => false];
        });

        if ($cancelResult['already_cancelled'] === false) {
            app(NotificationService::class)->notifyOrderCancelled($cancelResult['order']);
        }

        return $cancelResult;
    }

    /**
     * Lepaskan reservasi seluruh pesanan unpaid yang telah melewati reservation_expires_at.
     * Aman dijalankan berulang kali dan secara bersamaan (idempotent + row locking).
     */
    public function expireDueOrders(?CarbonInterface $referenceTime = null): int
    {
        $now = $referenceTime ?? now();

        $dueIds = Order::where('order_status', Order::STATUS_PENDING_PAYMENT)
            ->whereIn('payment_status', [Order::PAYMENT_UNPAID, Order::PAYMENT_PENDING])
            ->where('reservation_status', Order::RESERVATION_RESERVED)
            ->whereNotNull('reservation_expires_at')
            ->where('reservation_expires_at', '<=', $now)
            ->orderBy('id_order', 'asc')
            ->pluck('id_order')
            ->all();

        $expiredCount = 0;

        foreach ($dueIds as $orderId) {
            // Jika sudah memiliki payment attempt Midtrans, DILARANG melepas reservasi lokal tanpa verifikasi Midtrans
            if (Payment::where('id_order', $orderId)->exists()) {
                $orderModel = Order::find($orderId);
                if ($orderModel && app(PaymentService::class)->expireOrderWithMidtransCheck($orderModel, $now)) {
                    $expiredCount++;
                }
                continue;
            }

            $didExpire = DB::transaction(function () use ($orderId, $now) {
                $order = Order::where('id_order', $orderId)
                    ->lockForUpdate()
                    ->first();

                if (
                    !$order
                    || $order->order_status !== Order::STATUS_PENDING_PAYMENT
                    || $order->payment_status !== Order::PAYMENT_UNPAID
                    || $order->reservation_status !== Order::RESERVATION_RESERVED
                    || $order->reservation_expires_at === null
                    || $order->reservation_expires_at->gt($now)
                ) {
                    return false;
                }

                $order->load('items');
                $this->releaseOrderVariantReservations($order->items);

                $order->update([
                    'order_status' => Order::STATUS_EXPIRED,
                    'payment_status' => Order::PAYMENT_EXPIRED,
                    'reservation_status' => Order::RESERVATION_EXPIRED,
                    'expired_at' => $now,
                ]);

                return true;
            });

            if ($didExpire) {
                $expiredCount++;
                $expiredOrder = Order::find($orderId);
                if ($expiredOrder) {
                    app(NotificationService::class)->notifyOrderExpired($expiredOrder);
                }
            }
        }

        return $expiredCount;
    }

    public function storeInfoPayload(): array
    {
        $name = trim((string) config('veloura.store.name', 'VELOURA'));
        $address = trim((string) config('veloura.store.address', ''));
        $phone = trim((string) config('veloura.store.phone', ''));
        $hours = trim((string) config('veloura.store.hours', ''));

        $isConfigured = $address !== '';

        return [
            'name' => $name !== '' ? $name : 'VELOURA',
            'address' => $isConfigured ? $address : null,
            'phone' => $phone !== '' ? $phone : null,
            'hours' => $hours !== '' ? $hours : null,
            'is_configured' => $isConfigured,
            'status_message' => $isConfigured
                ? 'Pengambilan langsung di toko (Click & Collect).'
                : 'Konfigurasi alamat dan jam operasional toko belum diatur oleh pengelola.',
        ];
    }

    private function loadOwnedCartItems(User $user, ?array $cartItemIds = null, bool $forUpdate = false): Collection
    {
        $query = Cart::with(['product.category', 'variant'])
            ->where('id_user', $user->id_user)
            ->orderBy('id_cart', 'asc');

        if ($cartItemIds !== null) {
            if (empty($cartItemIds)) {
                return collect();
            }

            // Pastikan seluruh ID yang diminta benar-benar milik user ini (tolak akses lintas akun)
            $foreignCount = Cart::whereIn('id_cart', $cartItemIds)
                ->where('id_user', '!=', $user->id_user)
                ->count();
            if ($foreignCount > 0) {
                throw new CheckoutDomainException(
                    403,
                    'forbidden_cart_access',
                    'Anda tidak memiliki izin untuk memproses item keranjang milik akun lain.'
                );
            }

            $query->whereIn('id_cart', $cartItemIds);
        }

        if ($forUpdate) {
            $query->lockForUpdate();
        }

        return $query->get();
    }

    /**
     * @return array<int, int>
     */
    private function aggregateVariantQuantities(Collection $cartItems): array
    {
        $totals = [];
        foreach ($cartItems as $cart) {
            if ($cart->id_variant === null) {
                continue;
            }
            $vid = (int) $cart->id_variant;
            $totals[$vid] = ($totals[$vid] ?? 0) + (int) $cart->quantity;
        }
        ksort($totals);
        return $totals;
    }

    private function buildCheckoutFingerprint(
        int $userId,
        ?array $cartItemIds,
        string $paymentMethod,
        string $notes,
        ?int $expectedGrandTotal
    ): string {
        $normalizedIds = $cartItemIds !== null ? $cartItemIds : [];
        sort($normalizedIds);

        return hash('sha256', json_encode([
            'user_id' => $userId,
            'cart_item_ids' => $normalizedIds,
            'payment_method' => $paymentMethod,
            'notes' => $notes,
            'expected_grand_total' => $expectedGrandTotal,
        ]));
    }

    private function releaseOrderVariantReservations(Collection $orderItems): void
    {
        $variantQtyMap = [];
        foreach ($orderItems as $item) {
            if ($item->id_variant === null) {
                continue;
            }
            $vid = (int) $item->id_variant;
            $variantQtyMap[$vid] = ($variantQtyMap[$vid] ?? 0) + (int) $item->quantity;
        }

        if (empty($variantQtyMap)) {
            return;
        }

        ksort($variantQtyMap);
        $lockedVariants = ProductVariant::whereIn('id_variant', array_keys($variantQtyMap))
            ->orderBy('id_variant', 'asc')
            ->lockForUpdate()
            ->get()
            ->keyBy('id_variant');

        foreach ($variantQtyMap as $vid => $qty) {
            $variant = $lockedVariants->get($vid);
            if (!$variant) {
                continue;
            }
            $nextReserved = max(0, (int) $variant->reserved_stock - $qty);
            // Physical stock TIDAK diubah saat pelepasan reservasi
            $variant->update(['reserved_stock' => $nextReserved]);
        }
    }
}
