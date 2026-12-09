<?php

namespace Tests\Feature;

use App\Models\Cart;
use App\Models\Category;
use App\Models\Order;
use App\Models\OrderItem;
use App\Models\Product;
use App\Models\ProductVariant;
use App\Models\User;
use Illuminate\Support\Facades\Hash;
use Tests\TestCase;

/**
 * Pengujian race-condition checkout bersamaan menggunakan dua proses PHP
 * dengan koneksi database MariaDB independen terhadap db_veloura_test.
 */
class ConcurrentCheckoutRaceTest extends TestCase
{
    public function test_two_independent_concurrent_checkouts_for_last_stock_never_oversell(): void
    {
        $suffix = uniqid('race_', true);
        $category = Category::firstOrCreate(
            ['category_name' => 'Tas Concurrency Test'],
            ['icon_url' => '', 'description' => 'Uji konkurensi']
        );

        $cust1 = User::create([
            'full_name' => 'Race Customer 1',
            'email' => "race1_{$suffix}@veloura.test",
            'username' => 'r1_' . substr(md5($suffix), 0, 8),
            'password' => Hash::make('StrongPass123!'),
            'role' => 'customer',
            'is_active' => true,
            'auth_provider' => 'manual',
            'created_at' => now(),
        ]);

        $cust2 = User::create([
            'full_name' => 'Race Customer 2',
            'email' => "race2_{$suffix}@veloura.test",
            'username' => 'r2_' . substr(md5($suffix . '2'), 0, 8),
            'password' => Hash::make('StrongPass123!'),
            'role' => 'customer',
            'is_active' => true,
            'auth_provider' => 'manual',
            'created_at' => now(),
        ]);

        $product = Product::create([
            'id_category' => $category->id_category,
            'product_name' => 'Race Product ' . $suffix,
            'price' => 200000,
            'stock' => 1,
            'sizes' => 'One Size',
            'colors' => 'Hitam',
            'description' => 'Stok tepat 1 unit untuk uji race condition.',
            'image_url' => '',
            'is_available' => true,
            'created_at' => now(),
            'updated_at' => now(),
        ]);

        $variant = ProductVariant::create([
            'id_product' => $product->id_product,
            'sku' => 'RACE-' . strtoupper(substr(md5($suffix), 0, 10)),
            'size' => 'One Size',
            'color' => 'Hitam',
            'stock' => 1,
            'reserved_stock' => 0,
            'is_active' => true,
        ]);

        $cart1 = Cart::create([
            'id_user' => $cust1->id_user,
            'id_product' => $product->id_product,
            'id_variant' => $variant->id_variant,
            'selected_size' => 'One Size',
            'selected_color' => 'Hitam',
            'quantity' => 1,
            'unit_price_snapshot' => 200000,
            'added_at' => now(),
        ]);

        $cart2 = Cart::create([
            'id_user' => $cust2->id_user,
            'id_product' => $product->id_product,
            'id_variant' => $variant->id_variant,
            'selected_size' => 'One Size',
            'selected_color' => 'Hitam',
            'quantity' => 1,
            'unit_price_snapshot' => 200000,
            'added_at' => now(),
        ]);

        $workerScript = tempnam(sys_get_temp_dir(), 'veloura_race_');
        $backendDir = base_path();
        $code = <<<'PHP'
<?php
require $argv[1] . '/vendor/autoload.php';
$app = require $argv[1] . '/bootstrap/app.php';
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();

$userId = (int) $argv[2];
$cartId = (int) $argv[3];
$key = $argv[4];
$startAt = (float) $argv[5];

// Tunggu hingga barrier waktu agar kedua koneksi masuk transaksi secara bersamaan
while (microtime(true) < $startAt) {
    usleep(5000);
}

$user = App\Models\User::findOrFail($userId);
$service = $app->make(App\Services\Transaction\OrderReservationService::class);

try {
    $res = $service->checkout($user, ['cart_item_ids' => [$cartId], 'payment_method' => 'qris'], $key);
    echo json_encode(['ok' => true, 'order_id' => $res['order']->id_order]);
} catch (App\Services\Transaction\CheckoutDomainException $e) {
    echo json_encode(['ok' => false, 'code' => $e->errorCode, 'status' => $e->statusCode]);
} catch (Throwable $e) {
    echo json_encode(['ok' => false, 'code' => 'exception', 'message' => $e->getMessage()]);
}
PHP;
        file_put_contents($workerScript, $code);

        try {
            $startAt = sprintf('%.4f', microtime(true) + 0.4);
            $phpBin = PHP_BINARY;

            $env = array_merge(getenv(), $_ENV, [
                'APP_ENV' => 'testing',
                'DB_DATABASE' => (string) config('database.connections.mysql.database'),
            ]);

            $cmd1 = [$phpBin, $workerScript, $backendDir, (string) $cust1->id_user, (string) $cart1->id_cart, 'race-k1-' . $suffix, $startAt];
            $cmd2 = [$phpBin, $workerScript, $backendDir, (string) $cust2->id_user, (string) $cart2->id_cart, 'race-k2-' . $suffix, $startAt];

            $descriptors = [
                0 => ['pipe', 'r'],
                1 => ['pipe', 'w'],
                2 => ['pipe', 'w'],
            ];

            $p1 = proc_open($cmd1, $descriptors, $pipes1, $backendDir, $env);
            $p2 = proc_open($cmd2, $descriptors, $pipes2, $backendDir, $env);

            $this->assertIsResource($p1);
            $this->assertIsResource($p2);

            fclose($pipes1[0]);
            fclose($pipes2[0]);

            $out1 = stream_get_contents($pipes1[1]);
            $out2 = stream_get_contents($pipes2[1]);
            fclose($pipes1[1]);
            fclose($pipes1[2]);
            fclose($pipes2[1]);
            fclose($pipes2[2]);

            proc_close($p1);
            proc_close($p2);

            $r1 = json_decode((string) $out1, true);
            $r2 = json_decode((string) $out2, true);

            $this->assertIsArray($r1, "Worker 1 output invalid: {$out1}");
            $this->assertIsArray($r2, "Worker 2 output invalid: {$out2}");

            $successCount = (($r1['ok'] ?? false) ? 1 : 0) + (($r2['ok'] ?? false) ? 1 : 0);
            $failResults = array_values(array_filter([$r1, $r2], fn ($r) => !($r['ok'] ?? false)));

            // Tepat SATU checkout berhasil dan SATU ditolak karena stok habis (tidak ada overselling)
            $this->assertSame(1, $successCount, 'Harus tepat 1 checkout berhasil untuk stok 1 unit.');
            $this->assertCount(1, $failResults);
            $this->assertSame(
                'insufficient_stock',
                $failResults[0]['code'] ?? null,
                'Unexpected worker failure: ' . json_encode($failResults[0])
            );

            $variant->refresh();
            $this->assertSame(1, (int) $variant->stock);
            $this->assertSame(1, (int) $variant->reserved_stock);
            $this->assertSame(0, (int) $variant->available_stock);
        } finally {
            @unlink($workerScript);
            $orderIds = Order::whereIn('id_user', [$cust1->id_user, $cust2->id_user])->pluck('id_order')->all();
            if (!empty($orderIds)) {
                OrderItem::whereIn('id_order', $orderIds)->delete();
                Order::whereIn('id_order', $orderIds)->delete();
            }
            Cart::whereIn('id_user', [$cust1->id_user, $cust2->id_user])->delete();
            ProductVariant::where('id_variant', $variant->id_variant)->delete();
            Product::where('id_product', $product->id_product)->delete();
            User::whereIn('id_user', [$cust1->id_user, $cust2->id_user])->delete();
        }
    }
}
