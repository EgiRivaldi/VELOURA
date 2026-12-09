<?php

namespace Tests\Feature;

use App\Models\Category;
use App\Models\Notification;
use App\Models\Order;
use App\Models\OrderFulfillmentEvent;
use App\Models\Payment;
use App\Models\PaymentMethod;
use App\Models\Product;
use App\Models\ProductVariant;
use App\Models\User;
use Illuminate\Foundation\Testing\DatabaseTransactions;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Http;
use Tests\TestCase;

class ClickCollectAndNotificationsPhase6Test extends TestCase
{
    use DatabaseTransactions;

    protected function setUp(): void
    {
        parent::setUp();

        config()->set('midtrans.enabled', true);
        config()->set('midtrans.is_production', false);
        config()->set('midtrans.allow_production', false);
        config()->set('midtrans.merchant_id', 'G999999999');
        config()->set('midtrans.server_key', 'SB-Mid-server-TEST-KEY-PHASE6');
        config()->set('midtrans.signature_secret_key', 'TEST-SIG-SECRET-PHASE6');

        PaymentMethod::firstOrCreate(
            ['method_type' => 'qris'],
            [
                'method_name' => 'QRIS',
                'admin_fee' => 0,
                'logo_url' => 'qris',
                'is_active' => true,
            ]
        );

        $this->registerMidtransFake();
    }

    private function registerMidtransFake(): void
    {
        $ordersByGatewayId = [];
        Http::fake([
            'https://api.sandbox.midtrans.com/v2/charge' => function ($req) use (&$ordersByGatewayId) {
                $gid = (string) $req->data()['transaction_details']['order_id'];
                $amount = (int) $req->data()['transaction_details']['gross_amount'];
                $txId = 'tx-p6-' . $gid;
                $ordersByGatewayId[$gid] = ['amount' => $amount, 'tx_id' => $txId];

                return Http::response([
                    'status_code' => '201',
                    'transaction_id' => $txId,
                    'order_id' => $gid,
                    'merchant_id' => 'G999999999',
                    'gross_amount' => number_format($amount, 2, '.', ''),
                    'currency' => 'IDR',
                    'payment_type' => 'qris',
                    'transaction_status' => 'pending',
                    'fraud_status' => 'accept',
                    'expiry_time' => now()->setTimezone('Asia/Jakarta')->addMinutes(30)->format('Y-m-d H:i:s'),
                    'actions' => [
                        [
                            'name' => 'generate-qr-code-v2',
                            'method' => 'GET',
                            'url' => "https://merchants-app.sbx.midtrans.com/v4/qris/gopay/{$txId}/qr-code",
                        ],
                    ],
                ], 200);
            },
            'https://api.sandbox.midtrans.com/v2/*/status' => function ($req) use (&$ordersByGatewayId) {
                preg_match('#/v2/([^/]+)/status$#', $req->url(), $m);
                $gid = rawurldecode($m[1] ?? '');
                $info = $ordersByGatewayId[$gid] ?? ['amount' => 40000, 'tx_id' => 'tx-p6-' . $gid];

                return Http::response([
                    'status_code' => '200',
                    'transaction_id' => $info['tx_id'],
                    'order_id' => $gid,
                    'merchant_id' => 'G999999999',
                    'gross_amount' => number_format($info['amount'], 2, '.', ''),
                    'currency' => 'IDR',
                    'payment_type' => 'qris',
                    'transaction_status' => 'settlement',
                    'fraud_status' => 'accept',
                    'settlement_time' => now()->setTimezone('Asia/Jakarta')->format('Y-m-d H:i:s'),
                ], 200);
            },
        ]);
    }

    private function createUser(string $role = 'customer', bool $active = true): User
    {
        return User::create([
            'full_name' => ucfirst($role) . ' Phase6',
            'email' => $role . '.' . uniqid('', true) . '@veloura.test',
            'password_hash' => Hash::make('VelouraP6!2026'),
            'role' => $role,
            'is_active' => $active,
            'created_at' => now(),
        ]);
    }

    /**
     * Membuat pesanan nyata + QRIS charge + settlement terverifikasi sehingga inventory_committed_at terisi.
     *
     * @return array{0: Order, 1: ProductVariant, 2: Payment}
     */
    private function createSettledOrder(User $customer, int $price = 40000, int $stock = 10, int $qty = 1): array
    {
        $category = Category::firstOrCreate(
            ['category_name' => 'Tas'],
            ['slug' => 'tas', 'icon' => 'bag']
        );

        $product = Product::create([
            'id_category' => $category->id_category,
            'product_name' => 'Veloura Bag P6 ' . uniqid('', true),
            'description' => 'Produk uji Phase 6 Click & Collect',
            'price' => $price,
            'stock' => $stock,
            'sizes' => 'One Size',
            'colors' => 'Rose Pink',
            'is_available' => true,
            'created_at' => now(),
            'updated_at' => now(),
        ]);

        $variant = ProductVariant::create([
            'id_product' => $product->id_product,
            'sku' => 'P6-' . strtoupper(substr(md5(uniqid('', true)), 0, 10)),
            'size' => 'One Size',
            'color' => 'Rose Pink',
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
            ->withHeader('X-Idempotency-Key', 'p6-chk-' . uniqid('', true))
            ->postJson('/api/v1/checkout', [
                'cart_item_ids' => [$cartId],
                'payment_method' => 'qris',
            ])
            ->assertStatus(201)
            ->json('data.id_order');

        $this->flushHeaders();

        $this->actingAs($customer, 'sanctum')
            ->postJson("/api/v1/orders/{$orderId}/payment")
            ->assertStatus(201);

        $this->actingAs($customer, 'sanctum')
            ->postJson("/api/v1/orders/{$orderId}/payment/refresh")
            ->assertOk()
            ->assertJsonPath('data.order.payment_status', Order::PAYMENT_PAID);

        $order = Order::findOrFail($orderId);
        $payment = Payment::where('id_order', $orderId)->firstOrFail();

        return [$order, $variant->fresh(), $payment];
    }

    public function test_admin_can_mark_paid_order_ready_is_idempotent_and_issues_unique_code_and_notification(): void
    {
        $customer = $this->createUser('customer');
        $otherCustomer = $this->createUser('customer');
        $admin = $this->createUser('admin');
        $inactiveAdmin = $this->createUser('admin', false);

        [$order, $variant] = $this->createSettledOrder($customer, 40000, 10, 2);
        $this->assertSame(8, $variant->stock);
        $this->assertSame(0, $variant->reserved_stock);

        // Guest, Customer, dan Admin nonaktif ditolak
        app('auth')->forgetGuards();
        $this->postJson("/api/v1/admin/orders/{$order->id_order}/ready-for-pickup")->assertStatus(401);
        $this->actingAs($customer, 'sanctum')
            ->postJson("/api/v1/admin/orders/{$order->id_order}/ready-for-pickup")
            ->assertStatus(403);
        $this->actingAs($inactiveAdmin, 'sanctum')
            ->postJson("/api/v1/admin/orders/{$order->id_order}/ready-for-pickup")
            ->assertStatus(403);

        // Admin Toko berhasil menandai Siap Diambil
        $readyResp = $this->actingAs($admin, 'sanctum')
            ->postJson("/api/v1/admin/orders/{$order->id_order}/ready-for-pickup")
            ->assertOk()
            ->assertJsonPath('data.order_status', Order::STATUS_READY_PICKUP)
            ->assertJsonPath('data.prepared_by_admin', $admin->id_user)
            ->assertJsonPath('data.pickup_code', null); // Admin tidak melihat raw code di list/ready response

        $order->refresh();
        $firstHash = $order->pickup_code_hash;
        $this->assertNotEmpty($firstHash);
        $this->assertNotEmpty($order->pickup_code_encrypted);
        $this->assertNotNull($order->ready_at);

        // Stok fisik TIDAK berkurang lagi
        $variant->refresh();
        $this->assertSame(8, $variant->stock);
        $this->assertSame(0, $variant->reserved_stock);

        // Request berulang bersifat idempoten: tidak mengganti kode & tidak menduplikasi notifikasi
        $this->actingAs($admin, 'sanctum')
            ->postJson("/api/v1/admin/orders/{$order->id_order}/ready-for-pickup")
            ->assertOk();
        $this->assertSame($firstHash, $order->fresh()->pickup_code_hash);
        $this->assertSame(
            1,
            Notification::where('id_user', $customer->id_user)
                ->where('type', 'order_ready')
                ->where('related_order_id', $order->id_order)
                ->count()
        );

        // Customer pemilik melihat Pickup Code VLR-XXXXXX pada detail pesanannya
        $custDetail = $this->actingAs($customer, 'sanctum')
            ->getJson("/api/v1/orders/{$order->id_order}")
            ->assertOk();
        $pickupCode = (string) $custDetail->json('data.pickup_code');
        $this->assertMatchesRegularExpression('/^VLR-[A-Z0-9]{6}$/', $pickupCode);

        // Customer lain ditolak melihat pesanan/kode
        $this->actingAs($otherCustomer, 'sanctum')
            ->getJson("/api/v1/orders/{$order->id_order}")
            ->assertStatus(403);

        // Notifikasi tidak mengandung Pickup Code mentah
        $readyNotif = Notification::where('id_user', $customer->id_user)
            ->where('type', 'order_ready')
            ->firstOrFail();
        $this->assertStringNotContainsString($pickupCode, $readyNotif->message);
    }

    public function test_pending_cancelled_expired_and_uncommitted_orders_cannot_be_marked_ready(): void
    {
        $customer = $this->createUser('customer');
        $admin = $this->createUser('admin');

        // 1. Pesanan pending (unpaid) ditolak
        $category = Category::firstOrCreate(['category_name' => 'Tas'], ['slug' => 'tas', 'icon' => 'bag']);
        $product = Product::create([
            'id_category' => $category->id_category,
            'product_name' => 'Unpaid Bag ' . uniqid(),
            'price' => 50000,
            'stock' => 5,
            'sizes' => 'One Size',
            'colors' => 'White',
            'is_available' => true,
            'created_at' => now(),
            'updated_at' => now(),
        ]);
        $variant = ProductVariant::create([
            'id_product' => $product->id_product,
            'sku' => 'P6-UNP-' . uniqid(),
            'size' => 'One Size',
            'color' => 'White',
            'stock' => 5,
            'reserved_stock' => 0,
            'is_active' => true,
        ]);
        $cartId = $this->actingAs($customer, 'sanctum')->postJson('/api/v1/cart/items', [
            'id_product' => $product->id_product,
            'id_variant' => $variant->id_variant,
            'quantity' => 1,
        ])->assertStatus(201)->json('data.id_cart');

        $pendingOrderId = $this->actingAs($customer, 'sanctum')
            ->withHeader('X-Idempotency-Key', 'p6-unp-' . uniqid('', true))
            ->postJson('/api/v1/checkout', ['cart_item_ids' => [$cartId], 'payment_method' => 'qris'])
            ->assertStatus(201)
            ->json('data.id_order');
        $this->flushHeaders();

        $this->actingAs($admin, 'sanctum')
            ->postJson("/api/v1/admin/orders/{$pendingOrderId}/ready-for-pickup")
            ->assertStatus(422)
            ->assertJsonPath('error_code', 'invalid_order_status_for_ready');

        // 2. Pesanan dibatalkan ditolak
        $this->actingAs($customer, 'sanctum')
            ->postJson("/api/v1/orders/{$pendingOrderId}/cancel")
            ->assertOk();
        $this->actingAs($admin, 'sanctum')
            ->postJson("/api/v1/admin/orders/{$pendingOrderId}/ready-for-pickup")
            ->assertStatus(422);

        // 3. Pesanan kedaluwarsa ditolak
        Order::where('id_order', $pendingOrderId)->update(['order_status' => Order::STATUS_EXPIRED]);
        $this->actingAs($admin, 'sanctum')
            ->postJson("/api/v1/admin/orders/{$pendingOrderId}/ready-for-pickup")
            ->assertStatus(422);

        // 4. Pesanan dengan inventory_committed_at = null atau reconciliation_required ditolak
        [$settledOrder, , $payment] = $this->createSettledOrder($customer, 45000, 5, 1);
        $payment->update(['inventory_committed_at' => null]);
        $this->actingAs($admin, 'sanctum')
            ->postJson("/api/v1/admin/orders/{$settledOrder->id_order}/ready-for-pickup")
            ->assertStatus(422)
            ->assertJsonPath('error_code', 'payment_settlement_unverified');

        $payment->update([
            'inventory_committed_at' => now(),
            'reconciliation_status' => Payment::RECONCILE_REQUIRED,
        ]);
        $this->actingAs($admin, 'sanctum')
            ->postJson("/api/v1/admin/orders/{$settledOrder->id_order}/ready-for-pickup")
            ->assertStatus(422)
            ->assertJsonPath('error_code', 'reconciliation_blocks_fulfillment');
    }

    public function test_pickup_validation_confirmation_single_use_cross_order_protection_and_no_double_stock_deduction(): void
    {
        $customer = $this->createUser('customer');
        $adminA = $this->createUser('admin');
        $adminB = $this->createUser('admin');

        [$order1, $variant1] = $this->createSettledOrder($customer, 40000, 10, 1);
        [$order2] = $this->createSettledOrder($customer, 55000, 10, 1);

        // Kedua pesanan ditandai Siap Diambil
        $this->actingAs($adminA, 'sanctum')
            ->postJson("/api/v1/admin/orders/{$order1->id_order}/ready-for-pickup")
            ->assertOk();
        $this->actingAs($adminA, 'sanctum')
            ->postJson("/api/v1/admin/orders/{$order2->id_order}/ready-for-pickup")
            ->assertOk();

        $code1 = (string) $this->actingAs($customer, 'sanctum')
            ->getJson("/api/v1/orders/{$order1->id_order}")
            ->json('data.pickup_code');
        $code2 = (string) $this->actingAs($customer, 'sanctum')
            ->getJson("/api/v1/orders/{$order2->id_order}")
            ->json('data.pickup_code');
        $this->assertNotSame($code1, $code2);

        // Kode tidak valid ditolak
        $this->actingAs($adminA, 'sanctum')
            ->postJson('/api/v1/admin/pickups/validate', ['pickup_code' => 'VLR-ZZZZZZ'])
            ->assertStatus(404);

        // Validasi kode1 berhasil tetapi BELUM menyelesaikan pesanan!
        $valResp = $this->actingAs($adminA, 'sanctum')
            ->postJson('/api/v1/admin/pickups/validate', ['pickup_code' => $code1])
            ->assertOk()
            ->assertJsonPath('data.order.id_order', $order1->id_order)
            ->assertJsonPath('data.order.invoice_number', $order1->invoice_number)
            ->assertJsonPath('data.order.is_sandbox', true);

        $token1 = (string) $valResp->json('data.confirmation_token');
        $this->assertSame(Order::STATUS_READY_PICKUP, $order1->fresh()->order_status);

        // Kode pesanan 1 tidak dapat dipakai untuk menyelesaikan pesanan 2
        $this->actingAs($adminA, 'sanctum')
            ->postJson('/api/v1/admin/pickups/complete', [
                'id_order' => $order2->id_order,
                'pickup_code' => $code1,
                'confirmation_token' => $token1,
            ])
            ->assertStatus(422)
            ->assertJsonPath('error_code', 'invalid_pickup_confirmation');

        // Admin B juga memvalidasi kode1 (simulasi 2 admin bersamaan)
        $valRespB = $this->actingAs($adminB, 'sanctum')
            ->postJson('/api/v1/admin/pickups/validate', ['pickup_code' => $code1])
            ->assertOk();
        $token1B = (string) $valRespB->json('data.confirmation_token');

        // Admin A mengonfirmasi penyerahan -> Selesai
        $this->actingAs($adminA, 'sanctum')
            ->postJson('/api/v1/admin/pickups/complete', [
                'id_order' => $order1->id_order,
                'pickup_code' => $code1,
                'confirmation_token' => $token1,
            ])
            ->assertOk()
            ->assertJsonPath('data.order_status', Order::STATUS_COMPLETED)
            ->assertJsonPath('data.pickup_code_redeemed', true)
            ->assertJsonPath('data.handed_over_by_admin', $adminA->id_user);

        // Admin B mencoba menyelesaikan ulang kode1 -> ditolak 409 pickup_code_already_used
        $this->actingAs($adminB, 'sanctum')
            ->postJson('/api/v1/admin/pickups/complete', [
                'id_order' => $order1->id_order,
                'pickup_code' => $code1,
                'confirmation_token' => $token1B,
            ])
            ->assertStatus(409)
            ->assertJsonPath('error_code', 'pickup_code_already_used');

        // Validasi ulang kode1 ditolak 409
        $this->actingAs($adminA, 'sanctum')
            ->postJson('/api/v1/admin/pickups/validate', ['pickup_code' => $code1])
            ->assertStatus(409)
            ->assertJsonPath('error_code', 'pickup_code_already_used');

        // Stok fisik & reserved_stock tidak berubah saat pengambilan (tetap 9 / 0)
        $variant1->refresh();
        $this->assertSame(9, $variant1->stock);
        $this->assertSame(0, $variant1->reserved_stock);

        // Audit trail fulfillment tercatat
        $this->assertSame(
            1,
            OrderFulfillmentEvent::where('id_order', $order1->id_order)
                ->where('action', 'pickup_completed')
                ->count()
        );

        // Pendapatan Sandbox tetap terisolasi dari verified_revenue Production
        $this->actingAs($adminA, 'sanctum')
            ->getJson('/api/v1/admin/orders')
            ->assertOk()
            ->assertJsonPath('summary.verified_revenue', 0);
    }

    public function test_pickup_validation_enforces_rate_limiting(): void
    {
        $admin = $this->createUser('admin');

        $hit429 = false;
        for ($i = 0; $i < 12; $i++) {
            $resp = $this->actingAs($admin, 'sanctum')
                ->postJson('/api/v1/admin/pickups/validate', ['pickup_code' => 'VLR-234567']);
            if ($resp->status() === 429) {
                $hit429 = true;
                break;
            }
        }

        $this->assertTrue($hit429, 'Endpoint validasi Pickup Code wajib menerapkan rate limiting (429).');
    }

    public function test_notifications_isolation_unread_count_deduplication_and_mark_read(): void
    {
        $custA = $this->createUser('customer');
        $custB = $this->createUser('customer');
        $admin = $this->createUser('admin');

        [$order] = $this->createSettledOrder($custA, 40000, 5, 1);

        // Admin menerima notifikasi pesanan baru yang perlu disiapkan
        $adminNotifs = $this->actingAs($admin, 'sanctum')
            ->getJson('/api/v1/notifications')
            ->assertOk();
        $this->assertGreaterThanOrEqual(1, $adminNotifs->json('unread_count'));

        // Tandai Siap Diambil -> notifikasi order_ready untuk custA
        $this->actingAs($admin, 'sanctum')
            ->postJson("/api/v1/admin/orders/{$order->id_order}/ready-for-pickup")
            ->assertOk();

        // custA memiliki notifikasi order_created, payment_verified, order_ready (3 unread, tanpa duplikasi)
        $custANotifs = $this->actingAs($custA, 'sanctum')
            ->getJson('/api/v1/notifications')
            ->assertOk();
        $this->assertSame(3, $custANotifs->json('unread_count'));

        $unreadResp = $this->actingAs($custA, 'sanctum')
            ->getJson('/api/v1/notifications/unread-count')
            ->assertOk()
            ->assertJsonPath('data.unread_count', 3);
        $this->assertSame(3, $unreadResp->json('data.unread_count'));

        $firstNotifId = $custANotifs->json('data.0.id_notification');

        // custB tidak dapat membaca atau menandai notifikasi custA
        $this->actingAs($custB, 'sanctum')
            ->getJson('/api/v1/notifications/unread-count')
            ->assertOk()
            ->assertJsonPath('data.unread_count', 0);

        $this->actingAs($custB, 'sanctum')
            ->patchJson("/api/v1/notifications/{$firstNotifId}/read")
            ->assertStatus(403);

        // custA menandai satu notifikasi sudah dibaca -> unread berkurang menjadi 2
        $this->actingAs($custA, 'sanctum')
            ->patchJson("/api/v1/notifications/{$firstNotifId}/read")
            ->assertOk()
            ->assertJsonPath('data.is_read', true);

        $this->actingAs($custA, 'sanctum')
            ->getJson('/api/v1/notifications/unread-count')
            ->assertOk()
            ->assertJsonPath('data.unread_count', 2);

        // custA menandai semua sudah dibaca -> unread menjadi 0
        $this->actingAs($custA, 'sanctum')
            ->postJson('/api/v1/notifications/read-all')
            ->assertOk()
            ->assertJsonPath('data.unread_count', 0);
    }

    public function test_notifications_pagination_ordering_and_nullable_historical_fields(): void
    {
        $cust = $this->createUser('customer');

        // Buat 3 notifikasi termasuk data historis dengan related_order_id/read_at/created_at nullable
        $n1 = Notification::create([
            'id_user' => $cust->id_user,
            'type' => 'system',
            'related_order_id' => null,
            'event_key' => null,
            'title' => 'Notifikasi Historis 1',
            'message' => 'Pesan historis tanpa order id.',
            'is_read' => false,
            'read_at' => null,
            'created_at' => null,
        ]);
        $n2 = Notification::create([
            'id_user' => $cust->id_user,
            'type' => 'order_ready',
            'related_order_id' => null,
            'event_key' => 'hist_key_' . uniqid(),
            'title' => 'Notifikasi Historis 2',
            'message' => 'Pesan kedua.',
            'is_read' => true,
            'read_at' => now(),
            'created_at' => now(),
        ]);
        $n3 = Notification::create([
            'id_user' => $cust->id_user,
            'type' => 'order_completed',
            'related_order_id' => null,
            'event_key' => 'hist_key_' . uniqid(),
            'title' => 'Notifikasi Terbaru 3',
            'message' => 'Pesan paling baru.',
            'is_read' => false,
            'read_at' => null,
            'created_at' => now(),
        ]);

        // Halaman 1 (per_page=2): urutan terbaru (n3 lalu n2), unread_count akurat = 2
        $page1 = $this->actingAs($cust, 'sanctum')
            ->getJson('/api/v1/notifications?per_page=2&page=1')
            ->assertOk()
            ->assertJsonPath('unread_count', 2)
            ->assertJsonPath('meta.total', 3)
            ->assertJsonPath('meta.per_page', 2)
            ->assertJsonPath('meta.last_page', 2)
            ->assertJsonPath('data.0.id_notification', $n3->id_notification)
            ->assertJsonPath('data.1.id_notification', $n2->id_notification);

        $this->assertCount(2, $page1->json('data'));

        // Halaman 2 memuat notifikasi historis dengan created_at=null tanpa error serialisasi
        $page2 = $this->actingAs($cust, 'sanctum')
            ->getJson('/api/v1/notifications?per_page=2&page=2')
            ->assertOk()
            ->assertJsonPath('data.0.id_notification', $n1->id_notification)
            ->assertJsonPath('data.0.related_order_id', null)
            ->assertJsonPath('data.0.created_at', null);

        $this->assertCount(1, $page2->json('data'));
    }
}
