<?php

namespace Tests\Feature;

use App\Models\Category;
use App\Models\Order;
use App\Models\Payment;
use App\Models\Product;
use App\Models\ProductVariant;
use App\Models\User;
use App\Services\Transaction\OrderReservationService;
use Illuminate\Foundation\Testing\DatabaseTransactions;
use Illuminate\Http\Client\ConnectionException;
use Illuminate\Support\Facades\Artisan;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Http;
use Tests\TestCase;

class MidtransPaymentGatewayPhase5Test extends TestCase
{
    use DatabaseTransactions;

    private const FAKE_MERCHANT_ID = 'G_TEST_MERCHANT';
    private const FAKE_SERVER_KEY = 'SB-Mid-server-FAKE_TEST_SERVER_KEY_ONLY';
    private const FAKE_SIGNATURE_SECRET = 'SB-Mid-sig-FAKE_TEST_SIGNATURE_SECRET_ONLY';

    protected function setUp(): void
    {
        parent::setUp();

        // Gunakan kredensial palsu khusus PHPUnit — tidak pernah menyentuh kredensial nyata atau jaringan nyata
        config()->set('midtrans.enabled', true);
        config()->set('midtrans.is_production', false);
        config()->set('midtrans.allow_production', false);
        config()->set('midtrans.merchant_id', self::FAKE_MERCHANT_ID);
        config()->set('midtrans.server_key', self::FAKE_SERVER_KEY);
        config()->set('midtrans.signature_secret_key', self::FAKE_SIGNATURE_SECRET);
        config()->set('midtrans.sandbox_base_url', 'https://api.sandbox.midtrans.com');
        config()->set('midtrans.acquirer', 'gopay');
    }

    private function createUser(string $role = 'customer'): User
    {
        $suffix = uniqid('', true);
        return User::create([
            'full_name' => 'P5 ' . ucfirst($role),
            'email' => "p5_{$role}_{$suffix}@veloura.test",
            'username' => "p5_{$role}_" . substr(md5($suffix), 0, 8),
            'password' => Hash::make('StrongPass123!'),
            'role' => $role,
            'is_active' => true,
            'auth_provider' => 'manual',
            'created_at' => now(),
        ]);
    }

    private function createReservedOrder(User $customer, int $price = 100000, int $stock = 10, int $qty = 3): array
    {
        $category = Category::firstOrCreate(
            ['category_name' => 'Tas P5'],
            ['icon_url' => '', 'description' => 'Kategori pengujian Phase 5']
        );

        $product = Product::create([
            'id_category' => $category->id_category,
            'product_name' => 'Veloura Bag P5 ' . uniqid(),
            'price' => $price,
            'stock' => $stock,
            'sizes' => 'One Size',
            'colors' => 'Pink Nude',
            'description' => 'Produk uji Midtrans Sandbox.',
            'image_url' => '',
            'is_available' => true,
            'created_at' => now(),
            'updated_at' => now(),
        ]);

        $variant = ProductVariant::create([
            'id_product' => $product->id_product,
            'sku' => 'P5-' . strtoupper(substr(md5(uniqid('', true)), 0, 10)),
            'size' => 'One Size',
            'color' => 'Pink Nude',
            'stock' => $stock,
            'reserved_stock' => 0,
            'is_active' => true,
        ]);

        $cartId = $this->actingAs($customer, 'sanctum')->postJson('/api/v1/cart/items', [
            'id_product' => $product->id_product,
            'id_variant' => $variant->id_variant,
            'quantity' => $qty,
        ])->assertStatus(201)->json('data.id_cart');

        $orderId = $this->actingAs($customer, 'sanctum')
            ->withHeader('X-Idempotency-Key', 'p5-chk-' . uniqid('', true))
            ->postJson('/api/v1/checkout', [
                'cart_item_ids' => [$cartId],
                'payment_method' => 'qris',
            ])
            ->assertStatus(201)
            ->json('data.id_order');

        $this->flushHeaders();

        return [Order::findOrFail($orderId), $product->fresh(), $variant->fresh()];
    }

    private function fakeChargeResponse(string $gatewayOrderId, int $amount, string $txId = 'tx-sandbox-001'): array
    {
        return [
            'status_code' => '201',
            'status_message' => 'QRIS transaction is created',
            'transaction_id' => $txId,
            'order_id' => $gatewayOrderId,
            'merchant_id' => self::FAKE_MERCHANT_ID,
            'gross_amount' => number_format($amount, 2, '.', ''),
            'currency' => 'IDR',
            'payment_type' => 'qris',
            'transaction_time' => now()->format('Y-m-d H:i:s'),
            'transaction_status' => 'pending',
            'fraud_status' => 'accept',
            'acquirer' => 'gopay',
            'expiry_time' => now()->addMinutes(30)->format('Y-m-d H:i:s'),
            'actions' => [
                [
                    'name' => 'generate-qr-code-v2',
                    'method' => 'GET',
                    'url' => "https://api.sandbox.midtrans.com/v2/qris/{$txId}/qr-code",
                ],
            ],
        ];
    }

    private function fakeStatusResponse(
        string $gatewayOrderId,
        int $amount,
        string $txStatus,
        string $txId = 'tx-sandbox-001',
        array $overrides = []
    ): array {
        return array_merge([
            'status_code' => $txStatus === 'settlement' ? '200' : '201',
            'transaction_id' => $txId,
            'order_id' => $gatewayOrderId,
            'merchant_id' => self::FAKE_MERCHANT_ID,
            'gross_amount' => number_format($amount, 2, '.', ''),
            'currency' => 'IDR',
            'payment_type' => 'qris',
            'transaction_status' => $txStatus,
            'fraud_status' => 'accept',
            'settlement_time' => now()->format('Y-m-d H:i:s'),
        ], $overrides);
    }

    public function test_sandbox_feature_flag_and_production_block_are_enforced(): void
    {
        $customer = $this->createUser('customer');
        [$order] = $this->createReservedOrder($customer);

        // 1. MIDTRANS_ENABLED=false blocks new charge with 503
        config()->set('midtrans.enabled', false);
        $this->actingAs($customer, 'sanctum')
            ->postJson("/api/v1/orders/{$order->id_order}/payment")
            ->assertStatus(503)
            ->assertJsonPath('error_code', 'midtrans_disabled');

        // 2. MIDTRANS_IS_PRODUCTION=true is strictly blocked with 403
        config()->set('midtrans.enabled', true);
        config()->set('midtrans.is_production', true);
        $this->actingAs($customer, 'sanctum')
            ->postJson("/api/v1/orders/{$order->id_order}/payment")
            ->assertStatus(403)
            ->assertJsonPath('error_code', 'production_blocked');
    }

    public function test_qris_charge_idempotency_ownership_amount_guard_and_no_secret_leakage(): void
    {
        $custA = $this->createUser('customer');
        $custB = $this->createUser('customer');
        [$order] = $this->createReservedOrder($custA, 150000, 10, 2); // grand_total = 300000

        // Manipulasi gross_amount ditolak
        $this->actingAs($custA, 'sanctum')
            ->postJson("/api/v1/orders/{$order->id_order}/payment", ['gross_amount' => 1000])
            ->assertStatus(422)
            ->assertJsonPath('error_code', 'amount_manipulation_rejected');

        // Akun lain tidak dapat membayar order Customer A
        $this->actingAs($custB, 'sanctum')
            ->postJson("/api/v1/orders/{$order->id_order}/payment")
            ->assertStatus(403);

        $chargeCalls = 0;
        Http::fake([
            'https://api.sandbox.midtrans.com/v2/charge' => function ($request) use (&$chargeCalls) {
                $chargeCalls++;
                $body = $request->data();
                $this->assertSame('qris', $body['payment_type']);
                $this->assertSame(300000, $body['transaction_details']['gross_amount']);
                $this->assertSame('gopay', $body['qris']['acquirer']);
                return Http::response(
                    $this->fakeChargeResponse($body['transaction_details']['order_id'], 300000, 'tx-idemp-001'),
                    200
                );
            },
        ]);

        // Charge pertama sukses
        $first = $this->actingAs($custA, 'sanctum')
            ->postJson("/api/v1/orders/{$order->id_order}/payment");
        $first->assertStatus(201)
            ->assertJsonPath('data.payment.attempt_status', Payment::ATTEMPT_PENDING)
            ->assertJsonPath('data.payment.is_sandbox', true)
            ->assertJsonPath('data.payment.amount_to_pay', 300000);

        // Tidak ada kebocoran kredensial pada response API
        $rawJson = $first->getContent();
        $this->assertStringNotContainsString(self::FAKE_SERVER_KEY, (string) $rawJson);
        $this->assertStringNotContainsString(self::FAKE_SIGNATURE_SECRET, (string) $rawJson);

        // Double-click / request kedua mengembalikan payment attempt yang sama tanpa memanggil POST /v2/charge lagi
        $second = $this->actingAs($custA, 'sanctum')
            ->postJson("/api/v1/orders/{$order->id_order}/payment");
        $second->assertStatus(200)
            ->assertJsonPath('data.payment.id_payment', $first->json('data.payment.id_payment'));

        $this->assertSame(1, $chargeCalls, 'Double-click tidak boleh mengirim POST /v2/charge dua kali.');
    }

    public function test_charge_timeout_recovery_and_404_grace_handling(): void
    {
        $customer = $this->createUser('customer');
        [$order] = $this->createReservedOrder($customer, 50000, 5, 1);

        // Skenario 1: Charge timeout diikuti GET /status 404 -> cek pertama tetap unknown & reconciliation_required
        Http::fake([
            'https://api.sandbox.midtrans.com/v2/charge' => fn () => throw new ConnectionException('cURL timeout'),
            'https://api.sandbox.midtrans.com/v2/*/status' => Http::response([
                'status_code' => '404',
                'status_message' => "Transaction doesn't exist.",
            ], 404),
        ]);

        $resp = $this->actingAs($customer, 'sanctum')
            ->postJson("/api/v1/orders/{$order->id_order}/payment");
        $resp->assertOk()
            ->assertJsonPath('data.payment.attempt_status', Payment::ATTEMPT_UNKNOWN)
            ->assertJsonPath('data.payment.reconciliation_status', Payment::RECONCILE_REQUIRED);

        // Cek kedua (404 terkonfirmasi 2x) menutup attempt secara aman agar tidak nyangkut selamanya
        $this->actingAs($customer, 'sanctum')
            ->postJson("/api/v1/orders/{$order->id_order}/payment/refresh")
            ->assertOk()
            ->assertJsonPath('data.payment.attempt_status', Payment::ATTEMPT_EXPIRED)
            ->assertJsonPath('data.payment.reconciliation_status', Payment::RECONCILE_RESOLVED);
    }

    public function test_status_validation_rejects_mismatches_and_pending_never_marks_paid(): void
    {
        $customer = $this->createUser('customer');
        [$order, , $variant] = $this->createReservedOrder($customer, 100000, 10, 2); // 200000

        $gatewayOrderId = null;
        $statusCall = 0;
        Http::fake([
            'https://api.sandbox.midtrans.com/v2/charge' => function ($req) use (&$gatewayOrderId) {
                $gatewayOrderId = $req->data()['transaction_details']['order_id'];
                return Http::response($this->fakeChargeResponse($gatewayOrderId, 200000, 'tx-val-001'), 200);
            },
            'https://api.sandbox.midtrans.com/v2/*/status' => function () use (&$gatewayOrderId, &$statusCall) {
                $statusCall++;
                return match ($statusCall) {
                    1 => Http::response($this->fakeStatusResponse($gatewayOrderId, 200000, 'pending', 'tx-val-001'), 200),
                    2 => Http::response($this->fakeStatusResponse($gatewayOrderId, 199000, 'settlement', 'tx-val-001'), 200),
                    3 => Http::response($this->fakeStatusResponse($gatewayOrderId, 200000, 'settlement', 'tx-val-001', ['payment_type' => 'bank_transfer']), 200),
                    4 => Http::response($this->fakeStatusResponse($gatewayOrderId, 200000, 'settlement', 'tx-val-001', ['currency' => 'USD']), 200),
                    5 => Http::response($this->fakeStatusResponse($gatewayOrderId, 200000, 'settlement', 'tx-val-001', ['fraud_status' => 'challenge']), 200),
                    default => Http::response($this->fakeStatusResponse($gatewayOrderId, 200000, 'settlement', 'tx-val-001', ['merchant_id' => 'WRONG_MERCHANT']), 200),
                };
            },
        ]);

        // Charge dulu
        $this->actingAs($customer, 'sanctum')
            ->postJson("/api/v1/orders/{$order->id_order}/payment")
            ->assertStatus(201);

        // 1. Pending -> tetap belum paid
        $this->actingAs($customer, 'sanctum')
            ->postJson("/api/v1/orders/{$order->id_order}/payment/refresh")
            ->assertOk()
            ->assertJsonPath('data.order.payment_status', Order::PAYMENT_PENDING);

        // 2-6. Semua mismatch -> reconciliation_required & stok TIDAK berkurang
        for ($i = 0; $i < 5; $i++) {
            $this->actingAs($customer, 'sanctum')
                ->postJson("/api/v1/orders/{$order->id_order}/payment/refresh")
                ->assertOk()
                ->assertJsonPath('data.payment.attempt_status', Payment::ATTEMPT_RECONCILIATION_REQUIRED)
                ->assertJsonPath('data.payment.reconciliation_status', Payment::RECONCILE_REQUIRED);
        }

        $variant->refresh();
        $this->assertSame(10, $variant->stock);
        $this->assertSame(2, $variant->reserved_stock);
    }

    public function test_verified_settlement_commits_stock_exactly_once_and_isolates_sandbox_revenue(): void
    {
        $customer = $this->createUser('customer');
        $admin = $this->createUser('admin');
        [$order, $product, $variant] = $this->createReservedOrder($customer, 100000, 10, 3); // 300000

        $gatewayOrderId = null;
        Http::fake([
            'https://api.sandbox.midtrans.com/v2/charge' => function ($req) use (&$gatewayOrderId) {
                $gatewayOrderId = $req->data()['transaction_details']['order_id'];
                return Http::response($this->fakeChargeResponse($gatewayOrderId, 300000, 'tx-settle-001'), 200);
            },
        ]);

        $this->actingAs($customer, 'sanctum')
            ->postJson("/api/v1/orders/{$order->id_order}/payment")
            ->assertStatus(201);

        // Sebelum settlement: physical=10, reserved=3, available=7
        $variant->refresh();
        $this->assertSame(10, $variant->stock);
        $this->assertSame(3, $variant->reserved_stock);
        $this->assertSame(7, $variant->available_stock);

        Http::fake([
            "https://api.sandbox.midtrans.com/v2/{$gatewayOrderId}/status" => Http::response(
                $this->fakeStatusResponse($gatewayOrderId, 300000, 'settlement', 'tx-settle-001'),
                200
            ),
        ]);

        // Refresh #1 -> settlement & atomic stock commit
        $this->actingAs($customer, 'sanctum')
            ->postJson("/api/v1/orders/{$order->id_order}/payment/refresh")
            ->assertOk()
            ->assertJsonPath('data.payment.attempt_status', Payment::ATTEMPT_SETTLED)
            ->assertJsonPath('data.order.payment_status', Order::PAYMENT_PAID)
            ->assertJsonPath('data.order.order_status', Order::STATUS_PAID)
            ->assertJsonPath('data.order.reservation_status', Order::RESERVATION_COMMITTED);

        // Setelah settlement: physical=7, reserved=0, available=7 (tidak berkurang dua kali!)
        $variant->refresh();
        $this->assertSame(7, $variant->stock);
        $this->assertSame(0, $variant->reserved_stock);
        $this->assertSame(7, $variant->available_stock);

        // Refresh #2 berulang -> tetap 7 (exactly-once!)
        $this->actingAs($customer, 'sanctum')
            ->postJson("/api/v1/orders/{$order->id_order}/payment/refresh")
            ->assertOk();

        $variant->refresh();
        $this->assertSame(7, $variant->stock);
        $this->assertSame(0, $variant->reserved_stock);

        // Audit stock_adjustments tercatat
        $this->assertDatabaseHas('stock_adjustments', [
            'id_product' => $product->id_product,
            'id_variant' => $variant->id_variant,
            'previous_stock' => 10,
            'new_stock' => 7,
            'delta' => -3,
        ]);

        // Isolasi Sandbox: Admin API tidak menghitung Sandbox settlement sebagai verified_revenue Production
        $adminSummary = $this->actingAs($admin, 'sanctum')
            ->getJson('/api/v1/admin/orders')
            ->assertOk();
        $this->assertSame(0, (int) $adminSummary->json('summary.verified_revenue'));
        $this->assertGreaterThanOrEqual(300000, (int) $adminSummary->json('summary.sandbox_settled_revenue'));
    }

    public function test_webhook_uses_signature_secret_key_verifies_via_get_status_handles_duplicates_and_out_of_order(): void
    {
        $customer = $this->createUser('customer');
        [$order, , $variant] = $this->createReservedOrder($customer, 80000, 6, 2); // 160000

        $gatewayOrderId = null;
        $statusMode = 'pending';
        Http::fake([
            'https://api.sandbox.midtrans.com/v2/charge' => function ($req) use (&$gatewayOrderId) {
                $gatewayOrderId = $req->data()['transaction_details']['order_id'];
                return Http::response($this->fakeChargeResponse($gatewayOrderId, 160000, 'tx-wh-001'), 200);
            },
            'https://api.sandbox.midtrans.com/v2/*/status' => function () use (&$gatewayOrderId, &$statusMode) {
                return Http::response(
                    $this->fakeStatusResponse($gatewayOrderId, 160000, $statusMode, 'tx-wh-001'),
                    200
                );
            },
        ]);

        $this->actingAs($customer, 'sanctum')
            ->postJson("/api/v1/orders/{$order->id_order}/payment")
            ->assertStatus(201);

        $grossStr = '160000.00';

        // 1. Signature dibuat dengan Server Key (BUKAN Signature Secret Key) -> DITOLAK 403!
        $wrongSigWithServerKey = hash('sha512', $gatewayOrderId . '200' . $grossStr . self::FAKE_SERVER_KEY);
        $this->postJson('/api/v1/payments/midtrans/notification', [
            'order_id' => $gatewayOrderId,
            'status_code' => '200',
            'gross_amount' => $grossStr,
            'transaction_id' => 'tx-wh-001',
            'transaction_status' => 'settlement',
            'signature_key' => $wrongSigWithServerKey,
        ])->assertStatus(403)->assertJsonPath('status', 'invalid_signature');

        // 2. Signature valid, payload klaim settlement, TAPI GET /status server-side masih pending -> TIDAK jadi paid!
        $validSig = hash('sha512', $gatewayOrderId . '200' . $grossStr . self::FAKE_SIGNATURE_SECRET);
        $this->postJson('/api/v1/payments/midtrans/notification', [
            'order_id' => $gatewayOrderId,
            'status_code' => '200',
            'gross_amount' => $grossStr,
            'transaction_id' => 'tx-wh-001',
            'transaction_status' => 'settlement',
            'signature_key' => $validSig,
        ])->assertOk();

        $variant->refresh();
        $this->assertSame(6, $variant->stock);
        $this->assertSame(2, $variant->reserved_stock);

        // 3. Sekarang GET /status benar-benar settlement -> webhook baru memproses settlement & commit stok 1x
        $statusMode = 'settlement';

        $validSig2 = hash('sha512', $gatewayOrderId . '200' . '160000' . self::FAKE_SIGNATURE_SECRET);
        $this->postJson('/api/v1/payments/midtrans/notification', [
            'order_id' => $gatewayOrderId,
            'status_code' => '200',
            'gross_amount' => '160000',
            'transaction_id' => 'tx-wh-001',
            'transaction_status' => 'settlement',
            'signature_key' => $validSig2,
        ])->assertOk()->assertJsonPath('status', 'processed');

        $variant->refresh();
        $this->assertSame(4, $variant->stock);
        $this->assertSame(0, $variant->reserved_stock);

        // 4. Duplicate webhook -> ignored
        $this->postJson('/api/v1/payments/midtrans/notification', [
            'order_id' => $gatewayOrderId,
            'status_code' => '200',
            'gross_amount' => '160000',
            'transaction_id' => 'tx-wh-001',
            'transaction_status' => 'settlement',
            'signature_key' => $validSig2,
        ])->assertOk()->assertJsonPath('status', 'duplicate_ignored');

        // 5. Out-of-order pending webhook setelah settled -> tidak menurunkan status
        $pendingSig = hash('sha512', $gatewayOrderId . '201' . $grossStr . self::FAKE_SIGNATURE_SECRET);
        $this->postJson('/api/v1/payments/midtrans/notification', [
            'order_id' => $gatewayOrderId,
            'status_code' => '201',
            'gross_amount' => $grossStr,
            'transaction_id' => 'tx-wh-001',
            'transaction_status' => 'pending',
            'signature_key' => $pendingSig,
        ])->assertOk();

        $order->refresh();
        $this->assertSame(Order::PAYMENT_PAID, $order->payment_status);
        $this->assertSame(Order::STATUS_PAID, $order->order_status);
    }

    public function test_late_settlement_after_reservation_released_flags_reconciliation_without_negative_stock(): void
    {
        $customer = $this->createUser('customer');
        [$order, , $variant] = $this->createReservedOrder($customer, 90000, 3, 2);

        $gatewayOrderId = null;
        Http::fake([
            'https://api.sandbox.midtrans.com/v2/charge' => function ($req) use (&$gatewayOrderId) {
                $gatewayOrderId = $req->data()['transaction_details']['order_id'];
                return Http::response($this->fakeChargeResponse($gatewayOrderId, 180000, 'tx-late-001'), 200);
            },
        ]);
        $this->actingAs($customer, 'sanctum')
            ->postJson("/api/v1/orders/{$order->id_order}/payment")
            ->assertStatus(201);

        // Simulasikan reservasi sudah terlepas lebih dulu
        $order->update(['reservation_status' => Order::RESERVATION_EXPIRED]);
        $variant->update(['reserved_stock' => 0]);

        Http::fake([
            "https://api.sandbox.midtrans.com/v2/{$gatewayOrderId}/status" => Http::response(
                $this->fakeStatusResponse($gatewayOrderId, 180000, 'settlement', 'tx-late-001'),
                200
            ),
        ]);

        $this->actingAs($customer, 'sanctum')
            ->postJson("/api/v1/orders/{$order->id_order}/payment/refresh")
            ->assertOk()
            ->assertJsonPath('data.payment.payment_status', Order::PAYMENT_PAID)
            ->assertJsonPath('data.payment.attempt_status', Payment::ATTEMPT_RECONCILIATION_REQUIRED)
            ->assertJsonPath('data.payment.reconciliation_status', Payment::RECONCILE_REQUIRED);

        // Stok fisik tidak dipaksa berkurang dan fakta pembayaran Customer tetap tersimpan
        $variant->refresh();
        $this->assertSame(3, $variant->stock);
        $this->assertSame(Order::PAYMENT_PAID, $order->fresh()->payment_status);
    }

    public function test_safe_cancel_expiration_network_failure_and_reconcile_command(): void
    {
        $customer = $this->createUser('customer');
        [$order, , $variant] = $this->createReservedOrder($customer, 75000, 5, 2); // 150000

        $gatewayOrderId = null;
        $phase = 'offline';
        $reconcileStep = 0;
        Http::fake([
            'https://api.sandbox.midtrans.com/v2/charge' => function ($req) use (&$gatewayOrderId) {
                $gatewayOrderId = $req->data()['transaction_details']['order_id'];
                return Http::response($this->fakeChargeResponse($gatewayOrderId, 150000, 'tx-exp-001'), 200);
            },
            'https://api.sandbox.midtrans.com/v2/*/status' => function () use (&$gatewayOrderId, &$phase, &$reconcileStep) {
                if ($phase === 'offline') {
                    throw new ConnectionException('offline');
                }
                $reconcileStep++;
                $st = $reconcileStep === 1 ? 'pending' : 'expire';
                return Http::response($this->fakeStatusResponse($gatewayOrderId, 150000, $st, 'tx-exp-001'), 200);
            },
            'https://api.sandbox.midtrans.com/v2/*/expire' => function () use (&$gatewayOrderId) {
                return Http::response($this->fakeStatusResponse($gatewayOrderId, 150000, 'expire', 'tx-exp-001'), 200);
            },
        ]);
        $this->actingAs($customer, 'sanctum')
            ->postJson("/api/v1/orders/{$order->id_order}/payment")
            ->assertStatus(201);

        // 1. Jika koneksi Midtrans gagal saat expiration -> reservasi TIDAK BOLEH dilepaskan!
        $order->update(['reservation_expires_at' => now()->subMinutes(10)]);

        $expiredCount = app(OrderReservationService::class)->expireDueOrders();
        $this->assertSame(0, $expiredCount);
        $variant->refresh();
        $this->assertSame(2, $variant->reserved_stock);

        // 2. Saat Midtrans dapat dihubungi dan mengonfirmasi expire -> reservasi dilepaskan aman via veloura:reconcile-payments
        $phase = 'online';

        Artisan::call('veloura:reconcile-payments');
        $variant->refresh();
        $this->assertSame(5, $variant->stock);
        $this->assertSame(0, $variant->reserved_stock);
        $this->assertSame(Order::STATUS_EXPIRED, $order->fresh()->order_status);

        // Jalankan ulang rekonsiliasi -> idempotent, stok tetap 5/0
        Artisan::call('veloura:reconcile-payments');
        $variant->refresh();
        $this->assertSame(5, $variant->stock);
        $this->assertSame(0, $variant->reserved_stock);
    }

    public function test_qr_proxy_enforces_ownership_and_blocks_ssrf_non_midtrans_hosts(): void
    {
        $custA = $this->createUser('customer');
        $custB = $this->createUser('customer');
        [$order] = $this->createReservedOrder($custA, 50000, 5, 1);

        $gatewayOrderId = null;
        Http::fake([
            'https://api.sandbox.midtrans.com/v2/charge' => function ($req) use (&$gatewayOrderId) {
                $gatewayOrderId = $req->data()['transaction_details']['order_id'];
                return Http::response($this->fakeChargeResponse($gatewayOrderId, 50000, 'tx-qr-001'), 200);
            },
            'https://api.sandbox.midtrans.com/v2/qris/tx-qr-001/qr-code' => Http::response(
                base64_decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg=='),
                200,
                ['Content-Type' => 'image/png']
            ),
        ]);

        $this->actingAs($custA, 'sanctum')
            ->postJson("/api/v1/orders/{$order->id_order}/payment")
            ->assertStatus(201);

        // Customer B ditolak (403)
        $this->actingAs($custB, 'sanctum')
            ->get("/api/v1/orders/{$order->id_order}/payment/qr")
            ->assertStatus(403);

        // Customer A menerima gambar PNG valid dengan header nosniff
        $qrResp = $this->actingAs($custA, 'sanctum')
            ->get("/api/v1/orders/{$order->id_order}/payment/qr");
        $qrResp->assertOk();
        $this->assertSame('image/png', $qrResp->headers->get('Content-Type'));
        $this->assertSame('nosniff', $qrResp->headers->get('X-Content-Type-Options'));

        // Uji proteksi SSRF: ubah qr_image_url ke host lokal/tidak sah -> diblokir 403 qr_host_not_allowed
        Payment::where('id_order', $order->id_order)->update([
            'qr_image_url' => 'http://127.0.0.1:8000/secret',
        ]);
        $this->actingAs($custA, 'sanctum')
            ->getJson("/api/v1/orders/{$order->id_order}/payment/qr")
            ->assertStatus(403)
            ->assertJsonPath('error_code', 'qr_host_not_allowed');
    }

    public function test_qr_proxy_accepts_sandbox_v4_merchants_app_and_v2_generate_qr_code(): void
    {
        $customer = $this->createUser('customer');
        [$orderV4] = $this->createReservedOrder($customer, 40000, 5, 1);
        [$orderV2] = $this->createReservedOrder($customer, 45000, 5, 1);

        $validPng = base64_decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==');
        $v4Url = 'https://merchants-app.sbx.midtrans.com/v4/qris/gopay/abc123token456/qr-code';
        $v2Url = 'https://api.sandbox.midtrans.com/v2/qris/tx-v2-only-001/qr-code';

        $chargeIdx = 0;
        Http::fake([
            'https://api.sandbox.midtrans.com/v2/charge' => function ($req) use (&$chargeIdx, $v4Url, $v2Url) {
                $chargeIdx++;
                $gid = $req->data()['transaction_details']['order_id'];
                if ($chargeIdx === 1) {
                    $resp = $this->fakeChargeResponse($gid, 40000, 'tx-v4-001');
                    $resp['actions'] = [
                        ['name' => 'generate-qr-code-v2', 'method' => 'GET', 'url' => $v4Url],
                    ];
                    return Http::response($resp, 200);
                }
                $resp = $this->fakeChargeResponse($gid, 45000, 'tx-v2-only-001');
                $resp['actions'] = [
                    ['name' => 'generate-qr-code', 'method' => 'GET', 'url' => $v2Url],
                ];
                return Http::response($resp, 200);
            },
            $v4Url => Http::response($validPng, 200, ['Content-Type' => 'image/png']),
            $v2Url => Http::response($validPng, 200, ['Content-Type' => 'image/png']),
        ]);

        // 1. generate-qr-code-v2 pada merchants-app.sbx.midtrans.com (/v4/qris/gopay/.../qr-code)
        $resV4 = $this->actingAs($customer, 'sanctum')
            ->postJson("/api/v1/orders/{$orderV4->id_order}/payment")
            ->assertStatus(201)
            ->assertJsonPath('data.payment.sandbox_qr_simulator_url', $v4Url);

        $this->actingAs($customer, 'sanctum')
            ->get("/api/v1/orders/{$orderV4->id_order}/payment/qr")
            ->assertOk()
            ->assertHeader('Content-Type', 'image/png');

        // 2. generate-qr-code pada api.sandbox.midtrans.com (/v2/qris/.../qr-code)
        $this->actingAs($customer, 'sanctum')
            ->postJson("/api/v1/orders/{$orderV2->id_order}/payment")
            ->assertStatus(201)
            ->assertJsonPath('data.payment.sandbox_qr_simulator_url', $v2Url);

        $this->actingAs($customer, 'sanctum')
            ->get("/api/v1/orders/{$orderV2->id_order}/payment/qr")
            ->assertOk()
            ->assertHeader('Content-Type', 'image/png');

        // 3. Pastikan sandbox_qr_simulator_url selalu null jika environment = production
        $paymentId = $resV4->json('data.payment.id_payment');
        Payment::where('id_payment', $paymentId)->update(['gateway_environment' => 'production']);
        $this->actingAs($customer, 'sanctum')
            ->getJson("/api/v1/orders/{$orderV4->id_order}/payment")
            ->assertOk()
            ->assertJsonPath('data.payment.is_sandbox', false)
            ->assertJsonPath('data.payment.sandbox_qr_simulator_url', null);
    }

    public function test_qr_proxy_blocks_invalid_hosts_http_private_network_ports_and_paths(): void
    {
        $customer = $this->createUser('customer');
        [$order] = $this->createReservedOrder($customer, 40000, 5, 1);

        Http::fake([
            'https://api.sandbox.midtrans.com/v2/charge' => function ($req) {
                $gid = $req->data()['transaction_details']['order_id'];
                return Http::response($this->fakeChargeResponse($gid, 40000, 'tx-ssrf-001'), 200);
            },
        ]);

        $this->actingAs($customer, 'sanctum')
            ->postJson("/api/v1/orders/{$order->id_order}/payment")
            ->assertStatus(201);

        $blockedHostUrls = [
            'https://api.midtrans.com/v2/qris/tx-1/qr-code',                      // Production host in Sandbox mode
            'https://evil.example.com/v4/qris/gopay/abc/qr-code',                 // Unauthorized external host
            'http://merchants-app.sbx.midtrans.com/v4/qris/gopay/abc/qr-code',    // HTTP without TLS
            'https://localhost/v2/qris/tx-1/qr-code',                             // Localhost
            'https://127.0.0.1/v2/qris/tx-1/qr-code',                             // Loopback IP
            'https://192.168.1.10/v2/qris/tx-1/qr-code',                          // Private network IP
            'https://merchants-app.sbx.midtrans.com:8443/v4/qris/gopay/a/qr-code',// Non-443 port
            'https://api.sandbox.midtrans.com@evil.com/v2/qris/tx-1/qr-code',     // Userinfo spoofing
        ];

        foreach ($blockedHostUrls as $badUrl) {
            Payment::where('id_order', $order->id_order)->update(['qr_image_url' => $badUrl]);
            $this->actingAs($customer, 'sanctum')
                ->getJson("/api/v1/orders/{$order->id_order}/payment/qr")
                ->assertStatus(403)
                ->assertJsonPath('error_code', 'qr_host_not_allowed');
        }

        // Valid host tetapi path tidak sesuai pola QRIS atau mengandung traversal
        $blockedPaths = [
            'https://merchants-app.sbx.midtrans.com/v4/qris/../admin/qr-code',
            'https://api.sandbox.midtrans.com/v2/internal/metadata',
        ];
        foreach ($blockedPaths as $badPathUrl) {
            Payment::where('id_order', $order->id_order)->update(['qr_image_url' => $badPathUrl]);
            $this->actingAs($customer, 'sanctum')
                ->getJson("/api/v1/orders/{$order->id_order}/payment/qr")
                ->assertStatus(403)
                ->assertJsonPath('error_code', 'qr_path_not_allowed');
        }
    }

    public function test_qr_proxy_blocks_redirects_and_invalid_image_content(): void
    {
        $customer = $this->createUser('customer');
        [$order] = $this->createReservedOrder($customer, 40000, 5, 1);

        $qrRedirectUrl = 'https://merchants-app.sbx.midtrans.com/v4/qris/gopay/redir-token/qr-code';
        $qrBadBodyUrl = 'https://merchants-app.sbx.midtrans.com/v4/qris/gopay/spoof-token/qr-code';

        Http::fake([
            'https://api.sandbox.midtrans.com/v2/charge' => function ($req) use ($qrRedirectUrl) {
                $gid = $req->data()['transaction_details']['order_id'];
                $resp = $this->fakeChargeResponse($gid, 40000, 'tx-redir-001');
                $resp['actions'] = [
                    ['name' => 'generate-qr-code-v2', 'method' => 'GET', 'url' => $qrRedirectUrl],
                ];
                return Http::response($resp, 200);
            },
            $qrRedirectUrl => Http::response('', 302, ['Location' => 'https://evil.example.com/pwn.png']),
            $qrBadBodyUrl => Http::response('<html>not a png</html>', 200, ['Content-Type' => 'image/png']),
        ]);

        $this->actingAs($customer, 'sanctum')
            ->postJson("/api/v1/orders/{$order->id_order}/payment")
            ->assertStatus(201);

        // 1. 302 Redirect ditolak
        $this->actingAs($customer, 'sanctum')
            ->getJson("/api/v1/orders/{$order->id_order}/payment/qr")
            ->assertStatus(502)
            ->assertJsonPath('error_code', 'qr_redirect_blocked');

        // 2. Content-Type image/png palsu (bukan magic bytes PNG) ditolak
        Payment::where('id_order', $order->id_order)->update(['qr_image_url' => $qrBadBodyUrl]);
        $this->actingAs($customer, 'sanctum')
            ->getJson("/api/v1/orders/{$order->id_order}/payment/qr")
            ->assertStatus(502)
            ->assertJsonPath('error_code', 'qr_invalid_image_content');
    }

    public function test_existing_pending_qris_is_recovered_without_creating_new_charge(): void
    {
        $customer = $this->createUser('customer');
        [$order] = $this->createReservedOrder($customer, 40000, 5, 1);

        $validPng = base64_decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==');
        $v4Url = 'https://merchants-app.sbx.midtrans.com/v4/qris/gopay/existing-token-001/qr-code';

        $chargeCalls = 0;
        $gatewayOrderId = null;
        Http::fake([
            'https://api.sandbox.midtrans.com/v2/charge' => function ($req) use (&$chargeCalls, &$gatewayOrderId, $v4Url) {
                $chargeCalls++;
                $gatewayOrderId = $req->data()['transaction_details']['order_id'];
                $resp = $this->fakeChargeResponse($gatewayOrderId, 40000, 'tx-recover-001');
                $resp['actions'] = [
                    ['name' => 'generate-qr-code-v2', 'method' => 'GET', 'url' => $v4Url],
                ];
                return Http::response($resp, 200);
            },
            'https://api.sandbox.midtrans.com/v2/*/status' => function () use (&$gatewayOrderId) {
                return Http::response(
                    $this->fakeStatusResponse($gatewayOrderId, 40000, 'pending', 'tx-recover-001') + [
                        'expiry_time' => '2026-12-09 14:15:56',
                    ],
                    200
                );
            },
            $v4Url => Http::response($validPng, 200, ['Content-Type' => 'image/png']),
        ]);

        // Charge awal
        $first = $this->actingAs($customer, 'sanctum')
            ->postJson("/api/v1/orders/{$order->id_order}/payment")
            ->assertStatus(201);
        $firstPaymentId = $first->json('data.payment.id_payment');

        // Pemanggilan ulang POST /payment + refresh + GET /qr TIDAK boleh membuat charge baru
        $second = $this->actingAs($customer, 'sanctum')
            ->postJson("/api/v1/orders/{$order->id_order}/payment")
            ->assertStatus(200);
        $this->assertSame($firstPaymentId, $second->json('data.payment.id_payment'));
        $this->assertSame(1, $chargeCalls);
        $this->assertSame(1, Payment::where('id_order', $order->id_order)->count());

        $this->actingAs($customer, 'sanctum')
            ->postJson("/api/v1/orders/{$order->id_order}/payment/refresh")
            ->assertOk()
            ->assertJsonPath('data.payment.id_payment', $firstPaymentId)
            ->assertJsonPath('data.payment.expired_at', '2026-12-09T07:15:56+00:00');

        $this->actingAs($customer, 'sanctum')
            ->get("/api/v1/orders/{$order->id_order}/payment/qr")
            ->assertOk()
            ->assertHeader('Content-Type', 'image/png');
    }

    public function test_midtrans_gmt7_timestamps_convert_to_utc_without_double_shift_and_preserve_expiration(): void
    {
        $customer = $this->createUser('customer');
        [$order] = $this->createReservedOrder($customer, 40000, 5, 1);

        $gatewayOrderId = null;
        Http::fake([
            'https://api.sandbox.midtrans.com/v2/charge' => function ($req) use (&$gatewayOrderId) {
                $gatewayOrderId = $req->data()['transaction_details']['order_id'];
                $resp = $this->fakeChargeResponse($gatewayOrderId, 40000, 'tx-tz-001');
                // Midtrans mengirim expiry_time dalam GMT+7 (WIB) tanpa offset
                $resp['transaction_time'] = '2026-12-09 13:45:56';
                $resp['expiry_time'] = '2026-12-09 14:15:56';
                return Http::response($resp, 200);
            },
            'https://api.sandbox.midtrans.com/v2/*/status' => function () use (&$gatewayOrderId) {
                return Http::response(
                    array_merge(
                        $this->fakeStatusResponse($gatewayOrderId, 40000, 'settlement', 'tx-tz-001'),
                        ['settlement_time' => '2026-12-09 13:52:10']
                    ),
                    200
                );
            },
        ]);

        $chargeRes = $this->actingAs($customer, 'sanctum')
            ->postJson("/api/v1/orders/{$order->id_order}/payment")
            ->assertStatus(201);

        // 14:15:56 WIB (GMT+7) wajib tersimpan dan diserialisasi sebagai 07:15:56 UTC (+00:00), BUKAN 14:15:56 UTC!
        $chargeRes->assertJsonPath('data.payment.expired_at', '2026-12-09T07:15:56+00:00');
        $payment = Payment::where('id_order', $order->id_order)->firstOrFail();
        $this->assertSame('2026-12-09 07:15:56', $payment->getRawOriginal('expired_at'));

        // Cek konversi timezone eksplisit tidak mengalami double conversion
        $service = app(\App\Services\Payment\PaymentService::class);
        $this->assertSame(
            '2026-12-09T07:15:56+00:00',
            $service->parseMidtransTime('2026-12-09 14:15:56')?->toIso8601String()
        );
        $this->assertSame(
            '2026-12-09T07:15:56+00:00',
            $service->parseMidtransTime('2026-12-09 14:15:56 +0700')?->toIso8601String()
        );

        // Cek settlement_time GMT+7 -> 06:52:10 UTC
        $this->actingAs($customer, 'sanctum')
            ->postJson("/api/v1/orders/{$order->id_order}/payment/refresh")
            ->assertOk()
            ->assertJsonPath('data.payment.settled_at', '2026-12-09T06:52:10+00:00')
            ->assertJsonPath('data.payment.paid_at', '2026-12-09T06:52:10+00:00');
    }

    public function test_sandbox_base_url_rejects_substring_spoof_userinfo_invalid_port_and_redirects(): void
    {
        $client = app(\App\Services\Payment\MidtransClient::class);

        $invalidEndpoints = [
            'https://sandbox.midtrans.com.attacker.test',
            'https://evil-api.sandbox.midtrans.com.attacker.test',
            'https://user:pass@api.sandbox.midtrans.com',
            'https://api.sandbox.midtrans.com:8443',
            'http://api.sandbox.midtrans.com',
            'https://api.midtrans.com',
            'https://api.sandbox.midtrans.com/extra?foo=bar',
        ];

        foreach ($invalidEndpoints as $badUrl) {
            config()->set('midtrans.sandbox_base_url', $badUrl);
            try {
                $client->assertSandboxReady(true);
                $this->fail("Endpoint tidak sah seharusnya ditolak: {$badUrl}");
            } catch (\App\Services\Payment\MidtransException $e) {
                $this->assertSame('invalid_sandbox_endpoint', $e->errorCode, "Failed for {$badUrl}");
            }
        }

        // Exact official Sandbox host dan port 443 diterima
        config()->set('midtrans.sandbox_base_url', 'https://api.sandbox.midtrans.com');
        $client->assertSandboxReady(true);

        config()->set('midtrans.sandbox_base_url', 'https://api.sandbox.midtrans.com:443');
        $client->assertSandboxReady(true);

        // Redirect 3xx pada Core API wajib ditolak
        config()->set('midtrans.sandbox_base_url', 'https://api.sandbox.midtrans.com');
        Http::fake([
            'https://api.sandbox.midtrans.com/v2/charge' => Http::response('', 302, [
                'Location' => 'https://attacker.test/steal',
            ]),
        ]);

        try {
            $client->chargeQris('VLR-REDIRECT-TEST-01', 40000);
            $this->fail('Redirect 302 seharusnya ditolak.');
        } catch (\App\Services\Payment\MidtransException $e) {
            $this->assertSame('gateway_redirect_blocked', $e->errorCode);
        }
    }
}
