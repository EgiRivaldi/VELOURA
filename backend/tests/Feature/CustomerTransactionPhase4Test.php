<?php

namespace Tests\Feature;

use App\Models\Cart;
use App\Models\Category;
use App\Models\Order;
use App\Models\Product;
use App\Models\ProductVariant;
use App\Models\User;
use App\Services\Transaction\OrderReservationService;
use Illuminate\Foundation\Testing\DatabaseTransactions;
use Illuminate\Support\Facades\Artisan;
use Illuminate\Support\Facades\Hash;
use Tests\TestCase;

class CustomerTransactionPhase4Test extends TestCase
{
    use DatabaseTransactions;

    private function createUser(string $role = 'customer', bool $isActive = true): User
    {
        $suffix = uniqid('', true);
        return User::create([
            'full_name' => 'P4 ' . ucfirst($role) . ' ' . substr($suffix, -4),
            'email' => "p4_{$role}_{$suffix}@veloura.test",
            'username' => "p4_{$role}_" . substr(md5($suffix), 0, 8),
            'password' => Hash::make('StrongPass123!'),
            'role' => $role,
            'is_active' => $isActive,
            'auth_provider' => 'manual',
            'created_at' => now(),
        ]);
    }

    private function createProductAndVariant(
        int $price = 250000,
        int $stock = 10,
        bool $isAvailable = true,
        bool $variantActive = true,
        ?int $originalPrice = null
    ): array {
        $category = Category::firstOrCreate(
            ['category_name' => 'Tas P4'],
            ['icon_url' => 'assets/icons/bag.svg', 'description' => 'Kategori pengujian Phase 4']
        );

        $product = Product::create([
            'id_category' => $category->id_category,
            'product_name' => 'Veloura Bag P4 ' . uniqid(),
            'price' => $price,
            'original_price' => $originalPrice,
            'stock' => $stock,
            'sizes' => 'One Size',
            'colors' => 'Pink Nude',
            'description' => 'Produk pengujian transaksi nyata Phase 4.',
            'image_url' => '',
            'is_available' => $isAvailable,
            'created_at' => now(),
            'updated_at' => now(),
        ]);

        $variant = ProductVariant::create([
            'id_product' => $product->id_product,
            'sku' => 'P4-' . strtoupper(substr(md5(uniqid('', true)), 0, 10)),
            'size' => 'One Size',
            'color' => 'Pink Nude',
            'stock' => $stock,
            'reserved_stock' => 0,
            'is_active' => $variantActive,
        ]);

        return [$product->fresh(), $variant->fresh()];
    }

    public function test_wishlist_persists_prevents_duplicates_and_isolates_customers(): void
    {
        $custA = $this->createUser('customer');
        $custB = $this->createUser('customer');
        [$product] = $this->createProductAndVariant();

        // Add to wishlist
        $this->actingAs($custA, 'sanctum')
            ->postJson('/api/v1/wishlist', ['id_product' => $product->id_product])
            ->assertStatus(201)
            ->assertJsonPath('data.id_product', $product->id_product);

        // Duplicate add is idempotent and does not create second row
        $this->actingAs($custA, 'sanctum')
            ->postJson('/api/v1/wishlist', ['id_product' => $product->id_product])
            ->assertStatus(200);

        $this->assertDatabaseCount('wishlists', 1);

        // Customer A sees it, Customer B does NOT
        $this->actingAs($custA, 'sanctum')
            ->getJson('/api/v1/wishlist')
            ->assertOk()
            ->assertJsonCount(1, 'data');

        $this->actingAs($custB, 'sanctum')
            ->getJson('/api/v1/wishlist')
            ->assertOk()
            ->assertJsonCount(0, 'data');

        // Customer B cannot delete Customer A's wishlist item
        $this->actingAs($custB, 'sanctum')
            ->deleteJson("/api/v1/wishlist/{$product->id_product}")
            ->assertStatus(404);

        // Customer A deletes own wishlist item
        $this->actingAs($custA, 'sanctum')
            ->deleteJson("/api/v1/wishlist/{$product->id_product}")
            ->assertOk();

        $this->assertDatabaseMissing('wishlists', [
            'id_user' => $custA->id_user,
            'id_product' => $product->id_product,
        ]);
    }

    public function test_cart_crud_validations_isolation_and_does_not_reserve_stock(): void
    {
        $custA = $this->createUser('customer');
        $custB = $this->createUser('customer');
        [$activeProduct, $activeVariant] = $this->createProductAndVariant(200000, 5, true, true);
        [$inactiveProduct, $inactiveVariant] = $this->createProductAndVariant(150000, 5, false, true);
        [, $inactiveOnlyVariant] = $this->createProductAndVariant(180000, 5, true, false);

        // Inactive product rejected
        $this->actingAs($custA, 'sanctum')->postJson('/api/v1/cart/items', [
            'id_product' => $inactiveProduct->id_product,
            'id_variant' => $inactiveVariant->id_variant,
            'quantity' => 1,
        ])->assertStatus(422)->assertJsonPath('error_code', 'product_inactive');

        // Inactive variant rejected
        $this->actingAs($custA, 'sanctum')->postJson('/api/v1/cart/items', [
            'id_product' => $inactiveOnlyVariant->id_product,
            'id_variant' => $inactiveOnlyVariant->id_variant,
            'quantity' => 1,
        ])->assertStatus(422)->assertJsonPath('error_code', 'invalid_variant');

        // Zero and negative quantity rejected
        $this->actingAs($custA, 'sanctum')->postJson('/api/v1/cart/items', [
            'id_product' => $activeProduct->id_product,
            'id_variant' => $activeVariant->id_variant,
            'quantity' => 0,
        ])->assertStatus(422);

        $this->actingAs($custA, 'sanctum')->postJson('/api/v1/cart/items', [
            'id_product' => $activeProduct->id_product,
            'id_variant' => $activeVariant->id_variant,
            'quantity' => -2,
        ])->assertStatus(422);

        // Quantity exceeding stock rejected
        $this->actingAs($custA, 'sanctum')->postJson('/api/v1/cart/items', [
            'id_product' => $activeProduct->id_product,
            'id_variant' => $activeVariant->id_variant,
            'quantity' => 6,
        ])->assertStatus(422)->assertJsonPath('error_code', 'insufficient_stock');

        // Valid add to cart succeeds and does NOT mutate physical or reserved stock
        $addResp = $this->actingAs($custA, 'sanctum')->postJson('/api/v1/cart/items', [
            'id_product' => $activeProduct->id_product,
            'id_variant' => $activeVariant->id_variant,
            'quantity' => 2,
        ]);
        $addResp->assertStatus(201)->assertJsonPath('data.quantity', 2);
        $cartId = (int) $addResp->json('data.id_cart');

        $activeVariant->refresh();
        $this->assertSame(5, $activeVariant->stock);
        $this->assertSame(0, $activeVariant->reserved_stock);

        // Update quantity
        $this->actingAs($custA, 'sanctum')
            ->patchJson("/api/v1/cart/items/{$cartId}", ['quantity' => 3])
            ->assertOk()
            ->assertJsonPath('data.quantity', 3);

        // Customer B cannot update or delete Customer A's cart item
        $this->actingAs($custB, 'sanctum')
            ->patchJson("/api/v1/cart/items/{$cartId}", ['quantity' => 1])
            ->assertStatus(403);
        $this->actingAs($custB, 'sanctum')
            ->deleteJson("/api/v1/cart/items/{$cartId}")
            ->assertStatus(403);

        // Customer A deletes own cart item
        $this->actingAs($custA, 'sanctum')
            ->deleteJson("/api/v1/cart/items/{$cartId}")
            ->assertOk();
        $this->assertDatabaseMissing('carts', ['id_cart' => $cartId]);
    }

    public function test_checkout_computes_price_server_side_rejects_manipulation_and_handles_price_change(): void
    {
        $cust = $this->createUser('customer');
        [$product, $variant] = $this->createProductAndVariant(249000, 10, true, true, 299000);

        $addResp = $this->actingAs($cust, 'sanctum')->postJson('/api/v1/cart/items', [
            'id_product' => $product->id_product,
            'id_variant' => $variant->id_variant,
            'quantity' => 2,
        ])->assertStatus(201);
        $cartId = (int) $addResp->json('data.id_cart');

        // Preview computes exact server totals with admin_fee = 0 (no dummy Rp750)
        $this->actingAs($cust, 'sanctum')
            ->postJson('/api/v1/checkout/preview', ['cart_item_ids' => [$cartId]])
            ->assertOk()
            ->assertJsonPath('data.subtotal_price', 498000)
            ->assertJsonPath('data.admin_fee', 0)
            ->assertJsonPath('data.grand_total', 498000);

        // Reject non-QRIS payment method
        $this->actingAs($cust, 'sanctum')
            ->withHeader('X-Idempotency-Key', 'key-non-qris-1')
            ->postJson('/api/v1/checkout', [
                'cart_item_ids' => [$cartId],
                'payment_method' => 'dana',
            ])
            ->assertStatus(422)
            ->assertJsonPath('error_code', 'invalid_payment_method');

        // Price changes on server before checkout -> expected_grand_total mismatch returns 409 price_changed
        $product->update(['price' => 260000]);
        $this->actingAs($cust, 'sanctum')
            ->withHeader('X-Idempotency-Key', 'key-price-change-1')
            ->postJson('/api/v1/checkout', [
                'cart_item_ids' => [$cartId],
                'payment_method' => 'qris',
                'expected_grand_total' => 498000,
            ])
            ->assertStatus(409)
            ->assertJsonPath('error_code', 'price_changed')
            ->assertJsonPath('data.latest_grand_total', 520000);

        // Even if client tries to send manipulated subtotal/grand_total/admin_fee fields, server ignores them!
        $checkoutResp = $this->actingAs($cust, 'sanctum')
            ->withHeader('X-Idempotency-Key', 'key-valid-checkout-1')
            ->postJson('/api/v1/checkout', [
                'cart_item_ids' => [$cartId],
                'payment_method' => 'qris',
                'expected_grand_total' => 520000,
                'subtotal_price' => 1000,
                'grand_total' => 1000,
                'admin_fee' => 750,
            ]);

        $checkoutResp->assertStatus(201)
            ->assertJsonPath('data.subtotal_price', 520000)
            ->assertJsonPath('data.admin_fee', 0)
            ->assertJsonPath('data.grand_total', 520000)
            ->assertJsonPath('data.order_status', Order::STATUS_PENDING_PAYMENT)
            ->assertJsonPath('data.payment_status', Order::PAYMENT_UNPAID)
            ->assertJsonPath('data.reservation_status', Order::RESERVATION_RESERVED)
            ->assertJsonPath('data.pickup_code', null);

        $invoice = (string) $checkoutResp->json('data.invoice_number');
        $orderId = (int) $checkoutResp->json('data.id_order');
        $this->assertMatchesRegularExpression('/^VLR-\d{8}-\d{6}$/', $invoice);

        // Physical stock stays 10, reserved_stock becomes 2, available_stock becomes 8
        $variant->refresh();
        $this->assertSame(10, $variant->stock);
        $this->assertSame(2, $variant->reserved_stock);
        $this->assertSame(8, $variant->available_stock);

        // Cart cleared after checkout
        $this->assertDatabaseMissing('carts', ['id_cart' => $cartId]);

        // Historical price snapshot remains 260000 even if product price later changes and product is deactivated
        $product->update(['price' => 999000, 'is_available' => false]);
        $this->actingAs($cust, 'sanctum')
            ->getJson("/api/v1/orders/{$orderId}")
            ->assertOk()
            ->assertJsonPath('data.grand_total', 520000)
            ->assertJsonPath('data.items.0.price_at_purchase', 260000);
    }

    public function test_checkout_idempotency_replays_identical_request_and_rejects_different_payload(): void
    {
        $cust = $this->createUser('customer');
        [$product, $variant] = $this->createProductAndVariant(150000, 10);

        $addResp = $this->actingAs($cust, 'sanctum')->postJson('/api/v1/cart/items', [
            'id_product' => $product->id_product,
            'id_variant' => $variant->id_variant,
            'quantity' => 3,
        ])->assertStatus(201);
        $cartId = (int) $addResp->json('data.id_cart');

        $key = 'idem-' . uniqid();
        $payload = [
            'cart_item_ids' => [$cartId],
            'payment_method' => 'qris',
            'notes' => 'Ambil sore',
            'expected_grand_total' => 450000,
        ];

        $first = $this->actingAs($cust, 'sanctum')
            ->withHeader('X-Idempotency-Key', $key)
            ->postJson('/api/v1/checkout', $payload);
        $first->assertStatus(201)->assertJsonPath('idempotent_replay', false);
        $orderId = (int) $first->json('data.id_order');

        // Exact retry returns SAME order (200) and does NOT double-reserve stock
        $replay = $this->actingAs($cust, 'sanctum')
            ->withHeader('X-Idempotency-Key', $key)
            ->postJson('/api/v1/checkout', $payload);
        $replay->assertStatus(200)
            ->assertJsonPath('idempotent_replay', true)
            ->assertJsonPath('data.id_order', $orderId);

        $variant->refresh();
        $this->assertSame(3, $variant->reserved_stock);

        // Same key with DIFFERENT payload rejected with 409 idempotency_conflict
        $conflict = $this->actingAs($cust, 'sanctum')
            ->withHeader('X-Idempotency-Key', $key)
            ->postJson('/api/v1/checkout', [
                'cart_item_ids' => [$cartId],
                'payment_method' => 'qris',
                'notes' => 'Catatan berbeda',
                'expected_grand_total' => 450000,
            ]);
        $conflict->assertStatus(409)->assertJsonPath('error_code', 'idempotency_conflict');
    }

    public function test_cancellation_and_expiration_release_reservation_exactly_once_without_changing_physical_stock(): void
    {
        $cust = $this->createUser('customer');
        [$product, $variant] = $this->createProductAndVariant(120000, 8);

        // Order 1: will be cancelled twice (idempotent check)
        $c1 = $this->actingAs($cust, 'sanctum')->postJson('/api/v1/cart/items', [
            'id_product' => $product->id_product,
            'id_variant' => $variant->id_variant,
            'quantity' => 3,
        ])->json('data.id_cart');

        $o1 = $this->actingAs($cust, 'sanctum')
            ->withHeader('X-Idempotency-Key', 'cancel-test-' . uniqid())
            ->postJson('/api/v1/checkout', ['cart_item_ids' => [$c1], 'payment_method' => 'qris'])
            ->assertStatus(201)
            ->json('data.id_order');

        $variant->refresh();
        $this->assertSame(8, $variant->stock);
        $this->assertSame(3, $variant->reserved_stock);

        // First cancel releases 3 reserved_stock
        $this->actingAs($cust, 'sanctum')
            ->postJson("/api/v1/orders/{$o1}/cancel", ['reason' => 'Berubah pikiran'])
            ->assertOk()
            ->assertJsonPath('already_cancelled', false)
            ->assertJsonPath('data.order_status', Order::STATUS_CANCELLED)
            ->assertJsonPath('data.reservation_status', Order::RESERVATION_RELEASED);

        $variant->refresh();
        $this->assertSame(8, $variant->stock);
        $this->assertSame(0, $variant->reserved_stock);

        // Second cancel is idempotent and does NOT underflow or double-release
        $this->actingAs($cust, 'sanctum')
            ->postJson("/api/v1/orders/{$o1}/cancel")
            ->assertOk()
            ->assertJsonPath('already_cancelled', true);

        $variant->refresh();
        $this->assertSame(8, $variant->stock);
        $this->assertSame(0, $variant->reserved_stock);

        // Order 2: will expire via Artisan command veloura:expire-orders
        $c2 = $this->actingAs($cust, 'sanctum')->postJson('/api/v1/cart/items', [
            'id_product' => $product->id_product,
            'id_variant' => $variant->id_variant,
            'quantity' => 4,
        ])->json('data.id_cart');

        $o2 = $this->actingAs($cust, 'sanctum')
            ->withHeader('X-Idempotency-Key', 'expire-test-' . uniqid())
            ->postJson('/api/v1/checkout', ['cart_item_ids' => [$c2], 'payment_method' => 'qris'])
            ->assertStatus(201)
            ->json('data.id_order');

        // Backdate reservation_expires_at in DB to simulate server expiration
        Order::where('id_order', $o2)->update([
            'reservation_expires_at' => now()->subMinutes(5),
        ]);

        Artisan::call('veloura:expire-orders');
        $variant->refresh();
        $this->assertSame(8, $variant->stock);
        $this->assertSame(0, $variant->reserved_stock);
        $this->assertDatabaseHas('orders', [
            'id_order' => $o2,
            'order_status' => Order::STATUS_EXPIRED,
            'payment_status' => Order::PAYMENT_EXPIRED,
            'reservation_status' => Order::RESERVATION_EXPIRED,
        ]);

        // Running expiration again is safe and expires 0 additional orders
        $secondRunCount = app(OrderReservationService::class)->expireDueOrders();
        $this->assertSame(0, $secondRunCount);
        $variant->refresh();
        $this->assertSame(8, $variant->stock);
        $this->assertSame(0, $variant->reserved_stock);
    }

    public function test_order_authorization_guest_block_and_admin_read_only_visibility_without_fake_revenue(): void
    {
        $custA = $this->createUser('customer');
        $custB = $this->createUser('customer');
        $admin = $this->createUser('admin');
        [$product, $variant] = $this->createProductAndVariant(300000, 5);

        // Guest cannot access wishlist, cart, checkout, or orders
        $this->getJson('/api/v1/wishlist')->assertStatus(401);
        $this->getJson('/api/v1/cart')->assertStatus(401);
        $this->postJson('/api/v1/checkout', ['payment_method' => 'qris'])->assertStatus(401);
        $this->getJson('/api/v1/orders')->assertStatus(401);

        // Customer A creates order
        $cartId = $this->actingAs($custA, 'sanctum')->postJson('/api/v1/cart/items', [
            'id_product' => $product->id_product,
            'id_variant' => $variant->id_variant,
            'quantity' => 1,
        ])->json('data.id_cart');

        $orderId = $this->actingAs($custA, 'sanctum')
            ->withHeader('X-Idempotency-Key', 'authz-test-' . uniqid())
            ->postJson('/api/v1/checkout', ['cart_item_ids' => [$cartId], 'payment_method' => 'qris'])
            ->assertStatus(201)
            ->json('data.id_order');

        // Customer B cannot view or cancel Customer A's order
        $this->actingAs($custB, 'sanctum')->getJson("/api/v1/orders/{$orderId}")->assertStatus(403);
        $this->actingAs($custB, 'sanctum')->postJson("/api/v1/orders/{$orderId}/cancel")->assertStatus(403);

        // Customer B sees 0 orders (strict isolation)
        $this->actingAs($custB, 'sanctum')
            ->getJson('/api/v1/orders')
            ->assertOk()
            ->assertJsonCount(0, 'data');

        // Admin cannot access customer checkout endpoint (role:customer)
        $this->actingAs($admin, 'sanctum')
            ->postJson('/api/v1/checkout', ['payment_method' => 'qris'])
            ->assertStatus(403);

        // Admin CAN read real orders, pending order is NOT counted as verified_revenue, and pickup_code is null
        $adminList = $this->actingAs($admin, 'sanctum')->getJson('/api/v1/admin/orders');
        $adminList->assertOk()
            ->assertJsonPath('summary.verified_revenue', 0);

        $this->actingAs($admin, 'sanctum')
            ->getJson("/api/v1/admin/orders/{$orderId}")
            ->assertOk()
            ->assertJsonPath('data.id_order', $orderId)
            ->assertJsonPath('data.payment_status', Order::PAYMENT_UNPAID)
            ->assertJsonPath('data.pickup_code', null);

        // Admin cannot lower physical stock below reserved_stock (Phase 3 + Phase 4 compatibility!)
        $this->actingAs($admin, 'sanctum')
            ->postJson("/api/v1/admin/variants/{$variant->id_variant}/adjust-stock", [
                'new_stock' => 0,
                'expected_stock' => 5,
                'reason' => 'Coba turunkan di bawah reservasi aktif',
            ])
            ->assertStatus(422)
            ->assertJsonPath('error_code', 'below_reserved_stock');
    }
}
