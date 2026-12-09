<?php

namespace Tests\Feature;

use App\Models\Category;
use App\Models\Product;
use App\Models\ProductVariant;
use Illuminate\Foundation\Testing\DatabaseTransactions;
use Tests\TestCase;

class CatalogEndpointsTest extends TestCase
{
    use DatabaseTransactions;

    public function test_categories_index_and_show_count_only_active_products(): void
    {
        $category = Category::create([
            'category_name' => 'Tas Test',
            'icon_url' => 'assets/icons/bag.svg',
            'description' => 'Kategori pengujian',
        ]);

        Product::create([
            'id_category' => $category->id_category,
            'product_name' => 'Produk Aktif',
            'price' => 250000,
            'stock' => 5,
            'sizes' => 'One Size',
            'colors' => 'Pink',
            'is_available' => true,
            'updated_at' => now(),
        ]);

        Product::create([
            'id_category' => $category->id_category,
            'product_name' => 'Produk Nonaktif',
            'price' => 300000,
            'stock' => 3,
            'sizes' => 'One Size',
            'colors' => 'Hitam',
            'is_available' => false,
            'updated_at' => now(),
        ]);

        $this->getJson('/api/v1/categories')
            ->assertOk()
            ->assertJson(['success' => true])
            ->assertJsonFragment(['category_name' => 'Tas Test']);

        $this->getJson("/api/v1/categories/{$category->id_category}")
            ->assertOk()
            ->assertJson([
                'success' => true,
                'data' => [
                    'id_category' => $category->id_category,
                    'products_count' => 1,
                ],
            ]);

        $this->getJson('/api/v1/categories/invalid-id')->assertStatus(404);
    }

    public function test_products_index_and_show_never_expose_inactive_products_or_variants(): void
    {
        $category = Category::create([
            'category_name' => 'Sepatu Test',
            'icon_url' => 'assets/icons/shoes.svg',
            'description' => 'Sepatu pengujian',
        ]);

        $activeProduct = Product::create([
            'id_category' => $category->id_category,
            'product_name' => 'Veloura Heels Aktif',
            'price' => 320000,
            'stock' => 10,
            'sizes' => '37, 38',
            'colors' => 'Pink Nude',
            'is_available' => true,
            'updated_at' => now(),
        ]);

        ProductVariant::create([
            'id_product' => $activeProduct->id_product,
            'sku' => 'VLR-TEST-ACT-37',
            'size' => '37',
            'color' => 'Pink Nude',
            'stock' => 6,
            'reserved_stock' => 2,
            'is_active' => true,
        ]);

        ProductVariant::create([
            'id_product' => $activeProduct->id_product,
            'sku' => 'VLR-TEST-INACT-38',
            'size' => '38',
            'color' => 'Pink Nude',
            'stock' => 4,
            'reserved_stock' => 0,
            'is_active' => false,
        ]);

        $inactiveProduct = Product::create([
            'id_category' => $category->id_category,
            'product_name' => 'Veloura Heels Nonaktif',
            'price' => 290000,
            'stock' => 5,
            'sizes' => '37',
            'colors' => 'Hitam',
            'is_available' => false,
            'updated_at' => now(),
        ]);

        // Index returns only active product and active variant, with available_stock = 6 - 2 = 4
        $indexResponse = $this->getJson("/api/v1/products?category_id={$category->id_category}&per_page=10");
        $indexResponse->assertOk()
            ->assertJson([
                'success' => true,
                'meta' => [
                    'per_page' => 10,
                    'total' => 1,
                ],
            ])
            ->assertJsonFragment(['product_name' => 'Veloura Heels Aktif'])
            ->assertJsonMissing(['product_name' => 'Veloura Heels Nonaktif'])
            ->assertJsonMissing(['sku' => 'VLR-TEST-INACT-38']);

        $this->assertSame(4, $indexResponse->json('data.0.available_stock'));
        $this->assertCount(1, $indexResponse->json('data.0.variants'));

        // Show returns active product with active variants only
        $showActive = $this->getJson("/api/v1/products/{$activeProduct->id_product}");
        $showActive->assertOk()
            ->assertJsonPath('data.available_stock', 4)
            ->assertJsonCount(1, 'data.variants')
            ->assertJsonMissing(['sku' => 'VLR-TEST-INACT-38']);

        // Show MUST NOT expose inactive product
        $this->getJson("/api/v1/products/{$inactiveProduct->id_product}")
            ->assertStatus(404)
            ->assertJson(['success' => false]);
    }

    public function test_products_index_validates_pagination_and_sorting_parameters(): void
    {
        $this->getJson('/api/v1/products?per_page=0')->assertStatus(422);
        $this->getJson('/api/v1/products?per_page=100')->assertStatus(422);
        $this->getJson('/api/v1/products?per_page=abc')->assertStatus(422);
        $this->getJson('/api/v1/products?page=0')->assertStatus(422);
        $this->getJson('/api/v1/products?sort_by=drop_table')->assertStatus(422);

        $this->getJson('/api/v1/products?per_page=5&page=1&sort_by=price_asc')
            ->assertOk()
            ->assertJsonPath('meta.per_page', 5);
    }
}
