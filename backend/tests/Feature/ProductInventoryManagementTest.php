<?php

namespace Tests\Feature;

use App\Models\Category;
use App\Models\Order;
use App\Models\OrderItem;
use App\Models\Product;
use App\Models\ProductVariant;
use App\Models\StockAdjustment;
use App\Models\User;
use Database\Seeders\CategorySeeder;
use Illuminate\Foundation\Testing\DatabaseTransactions;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Storage;
use Tests\TestCase;

class ProductInventoryManagementTest extends TestCase
{
    use DatabaseTransactions;

    private function createUser(string $role, bool $isActive = true): User
    {
        $suffix = uniqid('', true);
        return User::create([
            'full_name' => 'Test ' . ucfirst($role),
            'email' => "p3_{$role}_{$suffix}@veloura.test",
            'username' => "p3_{$role}_" . substr(md5($suffix), 0, 8),
            'password' => Hash::make('StrongPass123!'),
            'role' => $role,
            'is_active' => $isActive,
            'auth_provider' => 'manual',
            'created_at' => now(),
        ]);
    }

    private function createCategory(string $name = 'Tas Uji'): Category
    {
        return Category::create([
            'category_name' => $name,
            'icon_url' => 'assets/icons/bag.svg',
            'description' => 'Kategori pengujian Phase 3.',
        ]);
    }

    private function createProductWithVariant(Category $category, array $productOverrides = [], array $variantOverrides = []): array
    {
        $product = Product::create(array_merge([
            'id_category' => $category->id_category,
            'product_name' => 'Produk Uji ' . uniqid(),
            'price' => 250000,
            'original_price' => null,
            'stock' => 10,
            'sizes' => 'One Size',
            'colors' => 'Pink Nude',
            'description' => 'Deskripsi produk uji nyata.',
            'image_url' => '',
            'is_available' => true,
            'created_at' => now(),
            'updated_at' => now(),
        ], $productOverrides));

        $variant = ProductVariant::create(array_merge([
            'id_product' => $product->id_product,
            'sku' => 'SKU-' . strtoupper(substr(md5(uniqid('', true)), 0, 10)),
            'size' => 'One Size',
            'color' => 'Pink Nude',
            'stock' => 10,
            'reserved_stock' => 0,
            'is_active' => true,
        ], $variantOverrides));

        $product->syncAggregateStock();

        return [$product->fresh(), $variant->fresh()];
    }

    public function test_category_seeder_is_idempotent_and_creates_no_demo_products(): void
    {
        $beforeProducts = Product::count();

        $this->seed(CategorySeeder::class);
        $afterFirst = Category::whereIn('category_name', ['Tas', 'Sepatu', 'Sandal', 'Dompet'])->count();

        $this->seed(CategorySeeder::class);
        $afterSecond = Category::whereIn('category_name', ['Tas', 'Sepatu', 'Sandal', 'Dompet'])->count();

        $this->assertSame(4, $afterFirst);
        $this->assertSame(4, $afterSecond);
        $this->assertSame($beforeProducts, Product::count());
    }

    public function test_public_categories_and_active_products_catalog_with_search_filter_pagination_and_in_stock(): void
    {
        $catTas = $this->createCategory('Tas Khusus P3');
        $catSepatu = $this->createCategory('Sepatu Khusus P3');

        [$inStockBag] = $this->createProductWithVariant(
            $catTas,
            ['product_name' => 'Veloura Tote Elegan P3', 'price' => 299000, 'is_available' => true],
            ['stock' => 5, 'reserved_stock' => 1]
        );
        [$outOfStockBag] = $this->createProductWithVariant(
            $catTas,
            ['product_name' => 'Veloura Clutch Habis P3', 'price' => 199000, 'is_available' => true],
            ['stock' => 2, 'reserved_stock' => 2]
        );
        [$inactiveBag] = $this->createProductWithVariant(
            $catTas,
            ['product_name' => 'Veloura Nonaktif P3', 'price' => 150000, 'is_available' => false],
            ['stock' => 10, 'reserved_stock' => 0]
        );
        [$shoes] = $this->createProductWithVariant(
            $catSepatu,
            ['product_name' => 'Veloura Heels P3', 'price' => 350000, 'is_available' => true],
            ['size' => '38', 'color' => 'Hitam', 'stock' => 4]
        );

        // Categories endpoint returns real DB categories
        $catResp = $this->getJson('/api/v1/categories');
        $catResp->assertOk()->assertJsonPath('success', true);
        $catIds = collect($catResp->json('data'))->pluck('id_category')->all();
        $this->assertContains($catTas->id_category, $catIds);

        // Filter category + in_stock=true excludes out-of-stock & inactive products
        $listResp = $this->getJson("/api/v1/products?category_id={$catTas->id_category}&in_stock=true&per_page=10");
        $listResp->assertOk()
            ->assertJsonPath('meta.per_page', 10)
            ->assertJsonPath('meta.total', 1);

        $returnedIds = collect($listResp->json('data'))->pluck('id_product')->all();
        $this->assertSame([$inStockBag->id_product], $returnedIds);
        $this->assertNotContains($outOfStockBag->id_product, $returnedIds);
        $this->assertNotContains($inactiveBag->id_product, $returnedIds);

        // Search keyword & category filter
        $searchResp = $this->getJson('/api/v1/products?search=Heels P3&sort_by=price_asc&per_page=5');
        $searchResp->assertOk();
        $searchIds = collect($searchResp->json('data'))->pluck('id_product')->all();
        $this->assertSame([$shoes->id_product], $searchIds);

        // Inactive product detail returns 404 for public Customer
        $this->getJson("/api/v1/products/{$inactiveBag->id_product}")
            ->assertStatus(404);
    }

    public function test_guest_and_customer_cannot_access_admin_product_or_inventory_endpoints(): void
    {
        $category = $this->createCategory('Tas Guard P3');
        [$product, $variant] = $this->createProductWithVariant($category);

        // Guest -> 401
        $this->getJson('/api/v1/admin/products')->assertStatus(401);
        $this->postJson('/api/v1/admin/products', ['product_name' => 'Hack'])->assertStatus(401);
        $this->postJson("/api/v1/admin/variants/{$variant->id_variant}/adjust-stock", [
            'new_stock' => 5,
            'reason' => 'Guest attempt',
        ])->assertStatus(401);

        // Customer -> 403
        $customer = $this->createUser('customer');
        $this->actingAs($customer, 'sanctum')
            ->getJson('/api/v1/admin/products')
            ->assertStatus(403);

        $this->actingAs($customer, 'sanctum')
            ->postJson('/api/v1/admin/products', [
                'id_category' => $category->id_category,
                'product_name' => 'Customer Illegal Product',
                'price' => 100000,
                'variants' => [['size' => 'M', 'color' => 'Hitam', 'stock' => 2]],
            ])
            ->assertStatus(403);

        $this->actingAs($customer, 'sanctum')
            ->postJson("/api/v1/admin/variants/{$variant->id_variant}/adjust-stock", [
                'new_stock' => 99,
                'reason' => 'Customer attempt',
            ])
            ->assertStatus(403);
    }

    public function test_admin_can_create_edit_persist_and_deactivate_product_with_variants(): void
    {
        $admin = $this->createUser('admin');
        $category = $this->createCategory('Sepatu Admin P3');

        // Create product with 2 variants
        $createResp = $this->actingAs($admin, 'sanctum')->postJson('/api/v1/admin/products', [
            'id_category' => $category->id_category,
            'product_name' => 'Veloura Loafer Klasik',
            'price' => 279000,
            'original_price' => 329000,
            'description' => 'Loafer kulit sintetis lembut untuk aktivitas harian.',
            'is_available' => true,
            'variants' => [
                ['sku' => 'VLR-LOAF-37-BLK', 'size' => '37', 'color' => 'Hitam', 'stock' => 4],
                ['sku' => 'VLR-LOAF-38-BLK', 'size' => '38', 'color' => 'Hitam', 'stock' => 6],
            ],
        ]);

        $createResp->assertStatus(201)
            ->assertJsonPath('success', true)
            ->assertJsonPath('data.product_name', 'Veloura Loafer Klasik')
            ->assertJsonPath('data.price', 279000)
            ->assertJsonPath('data.original_price', 329000)
            ->assertJsonPath('data.stock', 10)
            ->assertJsonPath('data.available_stock', 10)
            ->assertJsonCount(2, 'data.variants');

        $productId = (int) $createResp->json('data.id_product');
        $variant1Id = (int) $createResp->json('data.variants.0.id_variant');
        $variant2Id = (int) $createResp->json('data.variants.1.id_variant');

        // Verify persistence in DB & public Customer API
        $this->assertDatabaseHas('products', [
            'id_product' => $productId,
            'product_name' => 'Veloura Loafer Klasik',
            'price' => 279000,
            'stock' => 10,
        ]);
        $this->getJson("/api/v1/products/{$productId}")
            ->assertOk()
            ->assertJsonPath('data.product_name', 'Veloura Loafer Klasik')
            ->assertJsonCount(2, 'data.variants');

        // Edit product price & variant stock
        $updateResp = $this->actingAs($admin, 'sanctum')->putJson("/api/v1/admin/products/{$productId}", [
            'product_name' => 'Veloura Loafer Klasik Edisi Baru',
            'price' => 289000,
            'original_price' => null,
            'variants' => [
                ['id_variant' => $variant1Id, 'sku' => 'VLR-LOAF-37-BLK', 'size' => '37', 'color' => 'Hitam', 'stock' => 7],
                ['id_variant' => $variant2Id, 'sku' => 'VLR-LOAF-38-BLK', 'size' => '38', 'color' => 'Hitam', 'stock' => 5],
            ],
        ]);

        $updateResp->assertOk()
            ->assertJsonPath('data.product_name', 'Veloura Loafer Klasik Edisi Baru')
            ->assertJsonPath('data.price', 289000)
            ->assertJsonPath('data.original_price', null)
            ->assertJsonPath('data.stock', 12);

        // Deactivate product safely
        $this->actingAs($admin, 'sanctum')
            ->patchJson("/api/v1/admin/products/{$productId}/status", ['is_available' => false])
            ->assertOk()
            ->assertJsonPath('data.is_available', false);

        // Hidden from Customer catalog, still visible in Admin listing
        $this->getJson("/api/v1/products/{$productId}")->assertStatus(404);
        $this->actingAs($admin, 'sanctum')
            ->getJson("/api/v1/admin/products/{$productId}")
            ->assertOk()
            ->assertJsonPath('data.is_available', false);
    }

    public function test_admin_product_validation_rejects_negative_price_negative_stock_and_duplicate_variants(): void
    {
        $admin = $this->createUser('admin');
        $category = $this->createCategory('Dompet Validasi P3');

        // Negative price
        $this->actingAs($admin, 'sanctum')->postJson('/api/v1/admin/products', [
            'id_category' => $category->id_category,
            'product_name' => 'Harga Negatif',
            'price' => -5000,
            'variants' => [['size' => 'One Size', 'color' => 'Hitam', 'stock' => 5]],
        ])->assertStatus(422)->assertJsonValidationErrors(['price']);

        // original_price <= price
        $this->actingAs($admin, 'sanctum')->postJson('/api/v1/admin/products', [
            'id_category' => $category->id_category,
            'product_name' => 'Diskon Tidak Valid',
            'price' => 200000,
            'original_price' => 150000,
            'variants' => [['size' => 'One Size', 'color' => 'Hitam', 'stock' => 5]],
        ])->assertStatus(422)->assertJsonValidationErrors(['original_price']);

        // Negative stock
        $this->actingAs($admin, 'sanctum')->postJson('/api/v1/admin/products', [
            'id_category' => $category->id_category,
            'product_name' => 'Stok Negatif',
            'price' => 100000,
            'variants' => [['size' => 'One Size', 'color' => 'Hitam', 'stock' => -2]],
        ])->assertStatus(422)->assertJsonValidationErrors(['variants.0.stock']);

        // Duplicate (size, color)
        $this->actingAs($admin, 'sanctum')->postJson('/api/v1/admin/products', [
            'id_category' => $category->id_category,
            'product_name' => 'Varian Duplikat',
            'price' => 100000,
            'variants' => [
                ['size' => '38', 'color' => 'Pink', 'stock' => 3],
                ['size' => '38', 'color' => 'pink', 'stock' => 4],
            ],
        ])->assertStatus(422)->assertJsonValidationErrors(['variants.1.size']);

        // Duplicate SKU against existing DB row
        [, $existingVariant] = $this->createProductWithVariant($category, [], ['sku' => 'VLR-UNIK-001']);
        $this->actingAs($admin, 'sanctum')->postJson('/api/v1/admin/products', [
            'id_category' => $category->id_category,
            'product_name' => 'SKU Duplikat',
            'price' => 100000,
            'variants' => [
                ['sku' => $existingVariant->sku, 'size' => 'One Size', 'color' => 'Krem', 'stock' => 2],
            ],
        ])->assertStatus(422)->assertJsonValidationErrors(['variants.0.sku']);
    }

    public function test_admin_image_upload_accepts_valid_image_serves_safely_and_rejects_malicious_files(): void
    {
        Storage::fake('public');
        $admin = $this->createUser('admin');
        $category = $this->createCategory('Tas Upload P3');
        [$product] = $this->createProductWithVariant($category);

        // 1. Upload valid PNG via standalone upload endpoint
        $validImage = UploadedFile::fake()->image('tas-pink.png', 300, 300);
        $uploadResp = $this->actingAs($admin, 'sanctum')->post('/api/v1/admin/uploads/product-image', [
            'image' => $validImage,
        ], ['Accept' => 'application/json']);

        $uploadResp->assertStatus(201)
            ->assertJsonPath('success', true);

        $filename = (string) $uploadResp->json('data.filename');
        $this->assertMatchesRegularExpression('/^prod_[a-f0-9-]+\.png$/', $filename);
        Storage::disk('public')->assertExists('products/' . $filename);

        // Media endpoint serves the file with nosniff header
        $mediaResp = $this->get("/api/v1/media/products/{$filename}");
        $mediaResp->assertOk();
        $this->assertSame('nosniff', $mediaResp->headers->get('X-Content-Type-Options'));

        // Attach & replace product image: old file removed after commit
        $firstImage = UploadedFile::fake()->image('tas-awal.png', 300, 300);
        $secondImage = UploadedFile::fake()->image('tas-baru.jpg', 400, 400);
        $attach1 = $this->actingAs($admin, 'sanctum')->post("/api/v1/admin/products/{$product->id_product}/image", [
            'image' => $firstImage,
        ], ['Accept' => 'application/json']);
        $attach1->assertOk();
        $firstUrl = (string) $attach1->json('data.image_url');
        preg_match('#/api/v1/media/products/([^/]+)$#', $firstUrl, $m1);
        $firstFile = $m1[1] ?? '';
        Storage::disk('public')->assertExists('products/' . $firstFile);

        $attach2 = $this->actingAs($admin, 'sanctum')->post("/api/v1/admin/products/{$product->id_product}/image", [
            'image' => $secondImage,
        ], ['Accept' => 'application/json']);
        $attach2->assertOk();
        $secondUrl = (string) $attach2->json('data.image_url');
        preg_match('#/api/v1/media/products/([^/]+)$#', $secondUrl, $m2);
        $secondFile = $m2[1] ?? '';
        Storage::disk('public')->assertExists('products/' . $secondFile);
        Storage::disk('public')->assertMissing('products/' . $firstFile);

        // 2. Reject PHP script disguised as .jpg
        $fakePhp = UploadedFile::fake()->createWithContent('shell.jpg', '<?php system($_GET["c"]); ?>');
        $this->actingAs($admin, 'sanctum')->post('/api/v1/admin/uploads/product-image', [
            'image' => $fakePhp,
        ], ['Accept' => 'application/json'])->assertStatus(422);

        // 3. Reject SVG file
        $svgFile = UploadedFile::fake()->createWithContent('xss.svg', '<svg onload="alert(1)"></svg>');
        $this->actingAs($admin, 'sanctum')->post('/api/v1/admin/uploads/product-image', [
            'image' => $svgFile,
        ], ['Accept' => 'application/json'])->assertStatus(422);

        // 4. Reject invalid media filename / traversal attempt
        $this->getJson('/api/v1/media/products/..env')->assertStatus(404);
    }

    public function test_stock_adjustment_records_audit_enforces_reserved_stock_and_handles_concurrency_conflict(): void
    {
        $admin = $this->createUser('admin');
        $category = $this->createCategory('Sandal Stok P3');
        [$product, $variant] = $this->createProductWithVariant(
            $category,
            ['stock' => 10],
            ['stock' => 10, 'reserved_stock' => 4]
        );

        // 1. Valid adjustment with matching expected_stock succeeds and writes audit row
        $okResp = $this->actingAs($admin, 'sanctum')->postJson(
            "/api/v1/admin/variants/{$variant->id_variant}/adjust-stock",
            [
                'new_stock' => 15,
                'expected_stock' => 10,
                'reason' => 'Restok barang datang dari supplier',
            ]
        );

        $okResp->assertOk()
            ->assertJsonPath('success', true)
            ->assertJsonPath('data.variant.stock', 15)
            ->assertJsonPath('data.variant.reserved_stock', 4)
            ->assertJsonPath('data.variant.available_stock', 11)
            ->assertJsonPath('data.product_stock', 15);

        $this->assertDatabaseHas('stock_adjustments', [
            'id_product' => $product->id_product,
            'id_variant' => $variant->id_variant,
            'adjusted_by' => $admin->id_user,
            'previous_stock' => 10,
            'new_stock' => 15,
            'delta' => 5,
            'reason' => 'Restok barang datang dari supplier',
        ]);

        // 2. Concurrent update with stale expected_stock (10 instead of 15) returns 409 stock_conflict
        $this->actingAs($admin, 'sanctum')->postJson(
            "/api/v1/admin/variants/{$variant->id_variant}/adjust-stock",
            [
                'new_stock' => 12,
                'expected_stock' => 10,
                'reason' => 'Admin kedua menggunakan data lama',
            ]
        )->assertStatus(409)
            ->assertJsonPath('error_code', 'stock_conflict')
            ->assertJsonPath('data.current_stock', 15);

        // 3. Reducing physical stock below reserved_stock (3 < 4) rejected with 422
        $this->actingAs($admin, 'sanctum')->postJson(
            "/api/v1/admin/variants/{$variant->id_variant}/adjust-stock",
            [
                'new_stock' => 3,
                'expected_stock' => 15,
                'reason' => 'Percobaan potong di bawah reservasi',
            ]
        )->assertStatus(422)
            ->assertJsonPath('error_code', 'below_reserved_stock');

        // 4. Negative stock rejected with 422
        $this->actingAs($admin, 'sanctum')->postJson(
            "/api/v1/admin/variants/{$variant->id_variant}/adjust-stock",
            [
                'new_stock' => -1,
                'reason' => 'Stok negatif',
            ]
        )->assertStatus(422);
    }

    public function test_product_with_historical_order_items_cannot_be_destructively_deleted(): void
    {
        $admin = $this->createUser('admin');
        $customer = $this->createUser('customer');
        $category = $this->createCategory('Tas Riwayat P3');
        [$product, $variant] = $this->createProductWithVariant($category);

        $order = Order::create([
            'id_user' => $customer->id_user,
            'invoice_number' => 'INV-TEST-' . strtoupper(substr(md5(uniqid('', true)), 0, 8)),
            'subtotal_price' => $product->price,
            'admin_fee' => 0,
            'grand_total' => $product->price,
            'order_status' => 'completed',
            'order_date' => now(),
        ]);

        OrderItem::create([
            'id_order' => $order->id_order,
            'id_product' => $product->id_product,
            'id_variant' => $variant->id_variant,
            'selected_size' => $variant->size,
            'selected_color' => $variant->color,
            'quantity' => 1,
            'price_at_purchase' => $product->price,
        ]);

        // Destructive DELETE blocked with 409 and row remains intact
        $this->actingAs($admin, 'sanctum')
            ->deleteJson("/api/v1/admin/products/{$product->id_product}")
            ->assertStatus(409)
            ->assertJsonPath('error_code', 'product_has_history');

        $this->assertDatabaseHas('products', ['id_product' => $product->id_product]);
        $this->assertDatabaseHas('product_variants', ['id_variant' => $variant->id_variant]);

        // Safe deactivation via PATCH /status still works and preserves historical rows
        $this->actingAs($admin, 'sanctum')
            ->patchJson("/api/v1/admin/products/{$product->id_product}/status", ['is_available' => false])
            ->assertOk()
            ->assertJsonPath('data.is_available', false);

        $this->assertDatabaseHas('products', [
            'id_product' => $product->id_product,
            'is_available' => 0,
        ]);
        $this->assertDatabaseHas('order_items', [
            'id_order' => $order->id_order,
            'id_product' => $product->id_product,
        ]);
    }

    public function test_admin_category_crud_prevents_duplicates_and_deleting_category_with_products(): void
    {
        $admin = $this->createUser('admin');

        $createResp = $this->actingAs($admin, 'sanctum')->postJson('/api/v1/admin/categories', [
            'category_name' => 'Aksesoris P3',
            'description' => 'Koleksi aksesoris fashion.',
        ]);
        $createResp->assertStatus(201);
        $catId = (int) $createResp->json('data.id_category');

        // Duplicate name rejected (case-insensitive)
        $this->actingAs($admin, 'sanctum')->postJson('/api/v1/admin/categories', [
            'category_name' => 'aksesoris p3',
        ])->assertStatus(422)->assertJsonValidationErrors(['category_name']);

        // Attach a product -> delete must be blocked with 409
        $cat = Category::findOrFail($catId);
        $this->createProductWithVariant($cat);

        $this->actingAs($admin, 'sanctum')
            ->deleteJson("/api/v1/admin/categories/{$catId}")
            ->assertStatus(409)
            ->assertJsonPath('error_code', 'category_in_use');
    }
}
