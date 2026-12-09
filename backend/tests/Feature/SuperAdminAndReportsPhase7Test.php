<?php

namespace Tests\Feature;

use App\Models\AdminAuditLog;
use App\Models\Category;
use App\Models\Order;
use App\Models\OrderItem;
use App\Models\Payment;
use App\Models\PaymentMethod;
use App\Models\Product;
use App\Models\ProductVariant;
use App\Models\User;
use Illuminate\Foundation\Testing\DatabaseTransactions;
use Illuminate\Support\Facades\Hash;
use Tests\TestCase;

class SuperAdminAndReportsPhase7Test extends TestCase
{
    use DatabaseTransactions;

    protected function setUp(): void
    {
        parent::setUp();

        PaymentMethod::firstOrCreate(
            ['method_type' => 'qris'],
            [
                'method_name' => 'QRIS',
                'admin_fee' => 0,
                'logo_url' => 'qris',
                'is_active' => true,
            ]
        );
    }

    private function createUser(string $role, bool $active = true, string $password = 'VelouraP7!2026'): User
    {
        return User::create([
            'full_name' => ucfirst($role) . ' P7 ' . substr(uniqid(), -4),
            'email' => $role . '.' . uniqid('', true) . '@veloura.test',
            'password' => Hash::make($password),
            'role' => $role,
            'is_active' => $active,
            'created_at' => now(),
        ]);
    }

    private function createProductWithVariant(int $price = 50000, int $stock = 10, int $reserved = 0, bool $active = true): array
    {
        $cat = Category::firstOrCreate(['category_name' => 'Tas'], ['slug' => 'tas', 'icon' => 'bag']);
        $prod = Product::create([
            'id_category' => $cat->id_category,
            'product_name' => 'Veloura P7 Item ' . substr(uniqid(), -5),
            'price' => $price,
            'stock' => $stock,
            'sizes' => 'One Size',
            'colors' => 'Pink',
            'is_available' => $active,
            'created_at' => now(),
            'updated_at' => now(),
        ]);
        $var = ProductVariant::create([
            'id_product' => $prod->id_product,
            'sku' => 'P7-' . strtoupper(substr(md5(uniqid('', true)), 0, 8)),
            'size' => 'One Size',
            'color' => 'Pink',
            'stock' => $stock,
            'reserved_stock' => $reserved,
            'is_active' => $active,
        ]);
        return [$prod, $var];
    }

    private function seedOrderWithPayment(
        User $customer,
        Product $product,
        ProductVariant $variant,
        int $qty,
        string $env,
        string $attemptStatus,
        string $paymentStatus,
        string $orderStatus,
        \Carbon\Carbon $timestampUtc,
        bool $createPaymentRow = true
    ): Order {
        $qris = PaymentMethod::where('method_type', 'qris')->firstOrFail();
        $total = $product->price * $qty;

        $order = Order::create([
            'invoice_number' => 'VLR-P7-' . strtoupper(substr(md5(uniqid('', true)), 0, 8)),
            'id_user' => $customer->id_user,
            'subtotal_price' => $total,
            'discount_total' => 0,
            'admin_fee' => 0,
            'grand_total' => $total,
            'order_status' => $orderStatus,
            'payment_status' => $paymentStatus,
            'reservation_status' => $paymentStatus === Order::PAYMENT_PAID ? Order::RESERVATION_COMMITTED : Order::RESERVATION_RESERVED,
            'order_date' => $timestampUtc,
            'picked_up_at' => $orderStatus === Order::STATUS_COMPLETED ? $timestampUtc : null,
        ]);

        OrderItem::create([
            'id_order' => $order->id_order,
            'id_product' => $product->id_product,
            'id_variant' => $variant->id_variant,
            'product_name_snapshot' => $product->product_name,
            'selected_size' => $variant->size,
            'selected_color' => $variant->color,
            'quantity' => $qty,
            'price_at_purchase' => $product->price,
            'line_total' => $total,
        ]);

        if ($createPaymentRow) {
            Payment::create([
                'id_order' => $order->id_order,
                'id_payment_method' => $qris->id_payment_method,
                'gateway_provider' => 'midtrans',
                'gateway_environment' => $env,
                'external_order_id' => 'VLRP-P7-' . strtoupper(substr(md5(uniqid('', true)), 0, 8)),
                'external_transaction_id' => 'tx-p7-' . uniqid('', true),
                'payment_type' => 'qris',
                'acquirer' => 'gopay',
                'payment_code' => 'VLRP-CODE-' . substr(uniqid(), -6),
                'amount_to_pay' => $total,
                'currency' => 'IDR',
                'attempt_number' => 1,
                'is_active_attempt' => false,
                'attempt_status' => $attemptStatus,
                'payment_status' => $paymentStatus,
                'gateway_status' => $attemptStatus === Payment::ATTEMPT_SETTLED ? 'settlement' : $attemptStatus,
                'paid_at' => $paymentStatus === Order::PAYMENT_PAID ? $timestampUtc : null,
                'settled_at' => $attemptStatus === Payment::ATTEMPT_SETTLED ? $timestampUtc : null,
                'expired_at' => $timestampUtc->copy()->addMinutes(30),
                'inventory_committed_at' => $attemptStatus === Payment::ATTEMPT_SETTLED ? $timestampUtc : null,
                'reconciliation_status' => Payment::RECONCILE_NONE,
            ]);
        }

        return $order;
    }

    public function test_super_admin_store_admin_crud_authorization_privilege_escalation_and_session_revocation(): void
    {
        $superAdmin = $this->createUser('super_admin');
        $normalAdmin = $this->createUser('admin');
        $customer = $this->createUser('customer');

        // Customer dan Admin biasa ditolak mengakses endpoint Super Admin
        $this->actingAs($customer, 'sanctum')->getJson('/api/v1/super-admin/admins')->assertStatus(403);
        $this->actingAs($normalAdmin, 'sanctum')->getJson('/api/v1/super-admin/admins')->assertStatus(403);
        $this->actingAs($normalAdmin, 'sanctum')->postJson('/api/v1/super-admin/admins', [
            'full_name' => 'Illegal',
            'email' => 'illegal@veloura.test',
            'password' => 'Secret1234',
            'password_confirmation' => 'Secret1234',
        ])->assertStatus(403);

        // Percobaan privilege escalation (role=super_admin) ditolak 403
        $this->actingAs($superAdmin, 'sanctum')->postJson('/api/v1/super-admin/admins', [
            'full_name' => 'Escalated Admin',
            'email' => 'escalated.' . uniqid() . '@veloura.test',
            'role' => 'super_admin',
            'password' => 'Secret1234',
            'password_confirmation' => 'Secret1234',
        ])->assertStatus(403)->assertJsonPath('error_code', 'privilege_escalation_blocked');

        // Super Admin membuat Admin Toko baru -> role dipaksa admin, password tidak dikembalikan
        $newEmail = 'staf.' . uniqid() . '@veloura.test';
        $createResp = $this->actingAs($superAdmin, 'sanctum')->postJson('/api/v1/super-admin/admins', [
            'full_name' => 'Rina Kasir',
            'email' => $newEmail,
            'phone_number' => '08123456789',
            'password' => 'VelouraAdm123',
            'password_confirmation' => 'VelouraAdm123',
        ])->assertStatus(201)
            ->assertJsonPath('data.role', 'admin')
            ->assertJsonPath('data.is_active', true);

        $this->assertArrayNotHasKey('password', $createResp->json('data'));
        $this->assertArrayNotHasKey('password_hash', $createResp->json('data'));
        $adminId = (int) $createResp->json('data.id_user');

        // Email duplikat ditolak 422
        $this->actingAs($superAdmin, 'sanctum')->postJson('/api/v1/super-admin/admins', [
            'full_name' => 'Duplicate',
            'email' => $newEmail,
            'password' => 'VelouraAdm123',
            'password_confirmation' => 'VelouraAdm123',
        ])->assertStatus(422);

        // Super Admin edit profil Admin
        $this->actingAs($superAdmin, 'sanctum')->patchJson("/api/v1/super-admin/admins/{$adminId}", [
            'full_name' => 'Rina Kasir Utama',
        ])->assertOk()->assertJsonPath('data.full_name', 'Rina Kasir Utama');

        // Tidak boleh mengubah akun Super Admin melalui endpoint /admins
        $this->actingAs($superAdmin, 'sanctum')->patchJson("/api/v1/super-admin/admins/{$superAdmin->id_user}/status", [
            'is_active' => false,
        ])->assertStatus(404);

        // Buat Sanctum token aktif untuk Admin baru:
        // Karena must_change_password=true, akses /admin/ping wajib ditolak (403) sebelum ganti password
        $newAdminUser = User::findOrFail($adminId);
        $plainToken = $newAdminUser->createToken('test-admin-session')->plainTextToken;
        app('auth')->forgetGuards();
        $this->withHeader('Authorization', 'Bearer ' . $plainToken)
            ->getJson('/api/v1/admin/ping')
            ->assertStatus(403)
            ->assertJsonPath('code', 'password_change_required');

        // Ganti password pertama kali -> must_change_password menjadi false & akses dibuka
        $this->withHeader('Authorization', 'Bearer ' . $plainToken)
            ->postJson('/api/v1/auth/change-password', [
                'current_password' => 'VelouraAdm123',
                'password' => 'VelouraNew456',
                'password_confirmation' => 'VelouraNew456',
            ])
            ->assertOk()
            ->assertJsonPath('data.user.must_change_password', false);

        $this->withHeader('Authorization', 'Bearer ' . $plainToken)
            ->getJson('/api/v1/admin/ping')
            ->assertOk();

        // Nonaktifkan akun Admin -> token dicabut, login ditolak, dan audit log tercatat
        $this->actingAs($superAdmin, 'sanctum')
            ->patchJson("/api/v1/super-admin/admins/{$adminId}/status", ['is_active' => false])
            ->assertOk()
            ->assertJsonPath('data.is_active', false);

        $this->assertSame(0, $newAdminUser->tokens()->count());

        // Login akun nonaktif ditolak 403
        app('auth')->forgetGuards();
        $this->postJson('/api/v1/auth/login', [
            'email' => $newEmail,
            'password' => 'VelouraNew456',
            'portal' => 'admin',
        ])->assertStatus(403);

        // Aktivasi kembali akun TIDAK memulihkan token lama yang telah dicabut
        $this->actingAs($superAdmin, 'sanctum')
            ->patchJson("/api/v1/super-admin/admins/{$adminId}/status", ['is_active' => true])
            ->assertOk()
            ->assertJsonPath('data.is_active', true);

        app('auth')->forgetGuards();
        $this->withHeader('Authorization', 'Bearer ' . $plainToken)
            ->getJson('/api/v1/admin/ping')
            ->assertStatus(401);

        // Audit log tercatat tanpa menyimpan password
        $logs = AdminAuditLog::where('target_id', (string) $adminId)->get();
        $this->assertGreaterThanOrEqual(3, $logs->count());
        foreach ($logs as $log) {
            $json = json_encode($log->changes_json);
            $this->assertStringNotContainsString('VelouraAdm123', (string) $json);
        }
    }

    public function test_dashboards_financial_isolation_wib_boundaries_best_selling_and_inventory(): void
    {
        $superAdmin = $this->createUser('super_admin');
        $admin = $this->createUser('admin');
        $customer = $this->createUser('customer');

        [$prodActive, $varActive] = $this->createProductWithVariant(40000, 10, 1, true);
        [$prodInactive, $varInactive] = $this->createProductWithVariant(60000, 3, 0, false);

        $nowUtc = now()->utc();

        // 1. Transaksi SANDBOX settlement sah (Rp 40.000 x 2 = Rp 80.000)
        $this->seedOrderWithPayment($customer, $prodActive, $varActive, 2, 'sandbox', Payment::ATTEMPT_SETTLED, Order::PAYMENT_PAID, Order::STATUS_COMPLETED, $nowUtc);
        // 2. Transaksi SANDBOX settlement untuk produk yang kemudian dinonaktifkan (Rp 60.000 x 1 = Rp 60.000)
        $this->seedOrderWithPayment($customer, $prodInactive, $varInactive, 1, 'sandbox', Payment::ATTEMPT_SETTLED, Order::PAYMENT_PAID, Order::STATUS_PAID, $nowUtc);
        // 3. Transaksi SANDBOX pending (TIDAK boleh masuk gross_sales)
        $this->seedOrderWithPayment($customer, $prodActive, $varActive, 1, 'sandbox', Payment::ATTEMPT_PENDING, Order::PAYMENT_PENDING, Order::STATUS_PENDING_PAYMENT, $nowUtc);
        // 4. Transaksi LEGACY tanpa payment row (TIDAK boleh dihitung sebagai pendapatan Production!)
        $this->seedOrderWithPayment($customer, $prodActive, $varActive, 1, 'production', Payment::ATTEMPT_SETTLED, Order::PAYMENT_PAID, Order::STATUS_COMPLETED, $nowUtc, false);

        // Admin Operational Dashboard
        $this->actingAs($admin, 'sanctum')
            ->getJson('/api/v1/admin/dashboard')
            ->assertOk()
            ->assertJsonPath('data.payments.production_verified_revenue', 0)
            ->assertJsonPath('data.payments.sandbox_settled_revenue', 140000)
            ->assertJsonPath('data.payments.sandbox_settled_count', 2);

        // Super Admin Dashboard: Production = Rp 0, Sandbox = Rp 140.000, Legacy terdeteksi terpisah
        $this->actingAs($superAdmin, 'sanctum')
            ->getJson('/api/v1/super-admin/dashboard?period=month&environment=sandbox')
            ->assertOk()
            ->assertJsonPath('data.period_metrics.sandbox_sales_total', 140000)
            ->assertJsonPath('data.period_metrics.production_verified_revenue', 0)
            ->assertJsonPath('data.lifetime_metrics.legacy_unverified_orders_count', 1);

        // Sales Report Sandbox vs Production
        $this->actingAs($superAdmin, 'sanctum')
            ->getJson('/api/v1/super-admin/reports/sales?period=month&environment=sandbox')
            ->assertOk()
            ->assertJsonPath('data.summary.gross_sales', 140000)
            ->assertJsonPath('data.summary.verified_transactions_count', 2);

        $this->actingAs($superAdmin, 'sanctum')
            ->getJson('/api/v1/super-admin/reports/sales?period=month&environment=production')
            ->assertOk()
            ->assertJsonPath('data.summary.gross_sales', 0)
            ->assertJsonPath('data.summary.verified_transactions_count', 0);

        // Invalid custom date range ditolak 422
        $this->actingAs($superAdmin, 'sanctum')
            ->getJson('/api/v1/super-admin/reports/sales?period=custom&start_date=2026-12-10&end_date=2026-12-01')
            ->assertStatus(422);

        // Best-Selling Products: mencakup produk aktif (2x) dan produk historis nonaktif (1x), mengecualikan pending
        $bestResp = $this->actingAs($superAdmin, 'sanctum')
            ->getJson('/api/v1/super-admin/reports/best-selling-products?period=month&environment=sandbox')
            ->assertOk();
        $this->assertCount(2, $bestResp->json('data.data'));
        $this->assertSame(2, $bestResp->json('data.data.0.qty_sold'));
        $this->assertSame(80000, $bestResp->json('data.data.0.sales_total'));

        // Inventory report read-only tidak mengubah stok
        $stockBefore = $varActive->fresh()->stock;
        $this->actingAs($superAdmin, 'sanctum')
            ->getJson('/api/v1/super-admin/reports/inventory?low_stock_threshold=5')
            ->assertOk()
            ->assertJsonPath('data.snapshot_type', 'current_live_inventory');
        $this->assertSame($stockBefore, $varActive->fresh()->stock);
    }

    public function test_csv_formula_injection_protection_pdf_export_authorization_and_store_settings(): void
    {
        $superAdmin = $this->createUser('super_admin');
        $admin = $this->createUser('admin');
        // Nama pelanggan mengandung formula Excel berbahaya (=CMD|...)
        $evilCustomer = User::create([
            'full_name' => '=SUM(1+1)*cmd',
            'email' => 'csv.formula.' . uniqid() . '@veloura.test',
            'password' => Hash::make('Secret1234'),
            'role' => 'customer',
            'is_active' => true,
            'created_at' => now(),
        ]);

        [$prod, $var] = $this->createProductWithVariant(40000, 10, 0, true);
        $this->seedOrderWithPayment($evilCustomer, $prod, $var, 1, 'sandbox', Payment::ATTEMPT_SETTLED, Order::PAYMENT_PAID, Order::STATUS_COMPLETED, now()->utc());

        // Ekspor tanpa otorisasi Super Admin ditolak
        $this->actingAs($admin, 'sanctum')
            ->get('/api/v1/super-admin/reports/sales/export?format=csv&environment=sandbox')
            ->assertStatus(403);

        // Ekspor CSV valid, mengandung UTF-8 BOM, dan menetralkan formula dengan tanda petik tunggal
        $csvResp = $this->actingAs($superAdmin, 'sanctum')
            ->get('/api/v1/super-admin/reports/sales/export?format=csv&period=month&environment=sandbox')
            ->assertOk();
        $csvBody = (string) $csvResp->getContent();
        $this->assertStringStartsWith("\xEF\xBB\xBF", $csvBody);
        $this->assertStringContainsString("'=SUM(1+1)*cmd", $csvBody);
        $this->assertStringContainsString('SANDBOX', $csvBody);

        // Ekspor PDF valid (%PDF-1.4) dan mengikuti filter
        $pdfResp = $this->actingAs($superAdmin, 'sanctum')
            ->get('/api/v1/super-admin/reports/sales/export?format=pdf&period=month&environment=sandbox')
            ->assertOk()
            ->assertHeader('Content-Type', 'application/pdf');
        $pdfBody = (string) $pdfResp->getContent();
        $this->assertStringStartsWith('%PDF-1.4', $pdfBody);
        $this->assertStringContainsString('VELOURA - LAPORAN PENJUALAN CLICK & COLLECT', $pdfBody);

        // Pengaturan Toko persisten oleh Super Admin, hanya info publik yang terlihat Customer
        $this->actingAs($admin, 'sanctum')
            ->putJson('/api/v1/super-admin/store-settings', ['store_name' => 'Blocked'])
            ->assertStatus(403);

        $this->actingAs($superAdmin, 'sanctum')
            ->putJson('/api/v1/super-admin/store-settings', [
                'store_name' => 'VELOURA Flagship',
                'pickup_address' => 'Jl. Teuku Umar No. 10, Kedaton',
                'contact_phone' => '081200001111',
                'contact_email' => 'store@veloura.id',
                'operating_hours' => '10:00 - 20:00 WIB',
                'pickup_instructions' => 'Tunjukkan kode pengambilan kepada kasir.',
                'low_stock_threshold' => 4,
            ])
            ->assertOk()
            ->assertJsonPath('data.is_configured', true)
            ->assertJsonPath('data.low_stock_threshold', 4);

        // Customer hanya melihat info publik (tidak ada low_stock_threshold / secret)
        $pubResp = $this->getJson('/api/v1/store/info')
            ->assertOk()
            ->assertJsonPath('data.name', 'VELOURA Flagship')
            ->assertJsonPath('data.is_configured', true);
        $this->assertArrayNotHasKey('low_stock_threshold', $pubResp->json('data'));
    }
}
