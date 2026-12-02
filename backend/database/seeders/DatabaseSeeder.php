<?php

namespace Database\Seeders;

use App\Models\Category;
use App\Models\PaymentMethod;
use App\Models\Product;
use App\Models\ProductVariant;
use App\Models\User;
use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\Hash;

class DatabaseSeeder extends Seeder
{
    /**
     * Seed the development database with initial catalog, users, and variants.
     */
    public function run(): void
    {
        // ------------------------------------------------------------------
        // 1. SEED TIGA ROLE AKUN PENGGUNA
        // ------------------------------------------------------------------
        $superAdmin = User::updateOrCreate(
            ['email' => 'owner@twinslady.test'],
            [
                'full_name' => 'Owner Twinslady (Super Admin)',
                'username' => 'owner_twinslady',
                'password' => Hash::make('SuperAdmin123!'),
                'role' => 'super_admin',
                'phone_number' => '08111222333',
                'auth_provider' => 'manual',
                'created_at' => now(),
            ]
        );

        $admin = User::updateOrCreate(
            ['email' => 'admin@twinslady.test'],
            [
                'full_name' => 'Siti Kasir Toko Kedaton',
                'username' => 'admin_kedaton',
                'password' => Hash::make('Admin123!'),
                'role' => 'admin',
                'phone_number' => '081234567891',
                'auth_provider' => 'manual',
                'created_by' => $superAdmin->id_user,
                'created_at' => now(),
            ]
        );

        User::updateOrCreate(
            ['email' => 'customer@twinslady.test'],
            [
                'full_name' => 'Aisyah Putri Pelanggan',
                'username' => 'aisyah_demo',
                'password' => Hash::make('Customer123!'),
                'role' => 'customer',
                'phone_number' => '081298765432',
                'auth_provider' => 'manual',
                'created_at' => now(),
            ]
        );

        // ------------------------------------------------------------------
        // 2. SEED 4 KATEGORI UTAMA TOKO TWINSLADY
        // ------------------------------------------------------------------
        $catTas = Category::updateOrCreate(
            ['category_name' => 'Tas'],
            [
                'icon_url' => 'assets/icons/bag.svg',
                'description' => 'Koleksi tas wanita elegan mulai dari shoulder bag, tote bag, hingga mini backpack.',
            ]
        );

        $catSepatu = Category::updateOrCreate(
            ['category_name' => 'Sepatu'],
            [
                'icon_url' => 'assets/icons/shoes.svg',
                'description' => 'Sepatu wanita berkualitas: heels, loafers, dan flat shoes yang nyaman dan stylish.',
            ]
        );

        $catSandal = Category::updateOrCreate(
            ['category_name' => 'Sandal'],
            [
                'icon_url' => 'assets/icons/sandals.svg',
                'description' => 'Sandal kasual, strappy sandals, dan platform wedges untuk aktivitas harian.',
            ]
        );

        $catDompet = Category::updateOrCreate(
            ['category_name' => 'Dompet'],
            [
                'icon_url' => 'assets/icons/wallet.svg',
                'description' => 'Dompet panjang, card wallet, dan koin pouch ringkas nan feminin.',
            ]
        );

        // ------------------------------------------------------------------
        // 3. SEED METODE PEMBAYARAN
        // ------------------------------------------------------------------
        PaymentMethod::updateOrCreate(
            ['method_name' => 'QRIS Instant (GoPay / OVO / ShopeePay)'],
            [
                'method_type' => 'qris',
                'admin_fee' => 750,
                'logo_url' => 'qris',
                'is_active' => true,
            ]
        );

        PaymentMethod::updateOrCreate(
            ['method_name' => 'DANA E-Wallet'],
            [
                'method_type' => 'ewallet',
                'admin_fee' => 1000,
                'logo_url' => 'dana',
                'is_active' => true,
            ]
        );

        PaymentMethod::updateOrCreate(
            ['method_name' => 'BCA Virtual Account'],
            [
                'method_type' => 'bank_transfer',
                'bank_code' => 'BCA',
                'admin_fee' => 2500,
                'logo_url' => 'bca',
                'is_active' => true,
            ]
        );

        // ------------------------------------------------------------------
        // 4. SEED PRODUK DAN PRODUCT VARIANTS (SSoT STOK)
        // ------------------------------------------------------------------

        // PRODUK 1: Tas Claire
        $p1 = Product::updateOrCreate(
            ['product_name' => 'Claire Shoulder Bag Premium'],
            [
                'id_category' => $catTas->id_category,
                'price' => 249000,
                'stock' => 14,
                'sizes' => 'One Size',
                'colors' => 'Pink Nude, Hitam, Moka',
                'description' => 'Tas bahu feminin dengan tali rantai berbalut kulit sintetis halus dan aksen hardware emas muda.',
                'image_url' => 'assets/images/placeholder_bag.png',
                'is_available' => true,
                'updated_at' => now(),
            ]
        );
        $this->seedVariants($p1, [
            ['sku' => 'TWL-TAS01-OS-PNK', 'size' => 'One Size', 'color' => 'Pink Nude', 'stock' => 6],
            ['sku' => 'TWL-TAS01-OS-BLK', 'size' => 'One Size', 'color' => 'Hitam', 'stock' => 5],
            ['sku' => 'TWL-TAS01-OS-MOK', 'size' => 'One Size', 'color' => 'Moka', 'stock' => 3],
        ]);

        // PRODUK 2: Tas Audrey
        $p2 = Product::updateOrCreate(
            ['product_name' => 'Audrey Quilted Tote Bag'],
            [
                'id_category' => $catTas->id_category,
                'price' => 289000,
                'stock' => 8,
                'sizes' => 'One Size',
                'colors' => 'Soft Pink, Putih Bersih, Hitam',
                'description' => 'Tote bag berkapasitas besar dengan jahitan motif quilting klasik.',
                'image_url' => 'assets/images/placeholder_bag.png',
                'is_available' => true,
                'updated_at' => now(),
            ]
        );
        $this->seedVariants($p2, [
            ['sku' => 'TWL-TAS02-OS-SPK', 'size' => 'One Size', 'color' => 'Soft Pink', 'stock' => 3],
            ['sku' => 'TWL-TAS02-OS-WHT', 'size' => 'One Size', 'color' => 'Putih Bersih', 'stock' => 3],
            ['sku' => 'TWL-TAS02-OS-BLK', 'size' => 'One Size', 'color' => 'Hitam', 'stock' => 2],
        ]);

        // PRODUK 3: Tas Chloe Mini Backpack
        $p3 = Product::updateOrCreate(
            ['product_name' => 'Chloe Mini Backpack Casual'],
            [
                'id_category' => $catTas->id_category,
                'price' => 219000,
                'stock' => 12,
                'sizes' => 'One Size',
                'colors' => 'Dusty Pink, Krem, Abu Terang',
                'description' => 'Tas ransel mini kasual dengan banyak kompartemen resleting fungsional.',
                'image_url' => 'assets/images/placeholder_bag.png',
                'is_available' => true,
                'updated_at' => now(),
            ]
        );
        $this->seedVariants($p3, [
            ['sku' => 'TWL-TAS03-OS-DPK', 'size' => 'One Size', 'color' => 'Dusty Pink', 'stock' => 5],
            ['sku' => 'TWL-TAS03-OS-CRM', 'size' => 'One Size', 'color' => 'Krem', 'stock' => 4],
            ['sku' => 'TWL-TAS03-OS-GRY', 'size' => 'One Size', 'color' => 'Abu Terang', 'stock' => 3],
        ]);

        // PRODUK 4: Sepatu Selena Pointed Heels
        $p4 = Product::updateOrCreate(
            ['product_name' => 'Selena Pointed Heels 5cm'],
            [
                'id_category' => $catSepatu->id_category,
                'price' => 319000,
                'stock' => 16,
                'sizes' => '36, 37, 38, 39, 40',
                'colors' => 'Pink Nude, Hitam Glossy',
                'description' => 'High heels dengan hak 5cm yang sangat kokoh dan empuk dipakai berjam-jam.',
                'image_url' => 'assets/images/placeholder_shoes.png',
                'is_available' => true,
                'updated_at' => now(),
            ]
        );
        $this->seedVariants($p4, [
            ['sku' => 'TWL-SPT01-36-PNK', 'size' => '36', 'color' => 'Pink Nude', 'stock' => 3],
            ['sku' => 'TWL-SPT01-37-PNK', 'size' => '37', 'color' => 'Pink Nude', 'stock' => 4],
            ['sku' => 'TWL-SPT01-38-PNK', 'size' => '38', 'color' => 'Pink Nude', 'stock' => 4],
            ['sku' => 'TWL-SPT01-39-PNK', 'size' => '39', 'color' => 'Pink Nude', 'stock' => 3],
            ['sku' => 'TWL-SPT01-40-BLK', 'size' => '40', 'color' => 'Hitam Glossy', 'stock' => 2],
        ]);

        // PRODUK 5: Sepatu Beatrice Classic Flat Shoes
        $p5 = Product::updateOrCreate(
            ['product_name' => 'Beatrice Classic Flat Shoes'],
            [
                'id_category' => $catSepatu->id_category,
                'price' => 199000,
                'stock' => 10,
                'sizes' => '36, 37, 38, 39',
                'colors' => 'Pink Pastel, Cokelat Muda',
                'description' => 'Sepatu flat kasual fleksibel anti selip dengan sol karet lentur.',
                'image_url' => 'assets/images/placeholder_shoes.png',
                'is_available' => true,
                'updated_at' => now(),
            ]
        );
        $this->seedVariants($p5, [
            ['sku' => 'TWL-SPT03-36-PST', 'size' => '36', 'color' => 'Pink Pastel', 'stock' => 3],
            ['sku' => 'TWL-SPT03-37-PST', 'size' => '37', 'color' => 'Pink Pastel', 'stock' => 3],
            ['sku' => 'TWL-SPT03-38-PST', 'size' => '38', 'color' => 'Pink Pastel', 'stock' => 2],
            ['sku' => 'TWL-SPT03-39-CKL', 'size' => '39', 'color' => 'Cokelat Muda', 'stock' => 2],
        ]);

        // PRODUK 6: Sandal Aurelia Strappy Flat Sandals
        $p6 = Product::updateOrCreate(
            ['product_name' => 'Aurelia Strappy Flat Sandals'],
            [
                'id_category' => $catSandal->id_category,
                'price' => 159000,
                'stock' => 20,
                'sizes' => '36, 37, 38, 39, 40',
                'colors' => 'Pink Pastel, Broken White',
                'description' => 'Sandal teplek tali silang cantik bernuansa santai tapi tetap modis.',
                'image_url' => 'assets/images/placeholder_sandals.png',
                'is_available' => true,
                'updated_at' => now(),
            ]
        );
        $this->seedVariants($p6, [
            ['sku' => 'TWL-SDL01-36-PST', 'size' => '36', 'color' => 'Pink Pastel', 'stock' => 4],
            ['sku' => 'TWL-SDL01-37-PST', 'size' => '37', 'color' => 'Pink Pastel', 'stock' => 5],
            ['sku' => 'TWL-SDL01-38-PST', 'size' => '38', 'color' => 'Pink Pastel', 'stock' => 5],
            ['sku' => 'TWL-SDL01-39-BWT', 'size' => '39', 'color' => 'Broken White', 'stock' => 3],
            ['sku' => 'TWL-SDL01-40-BWT', 'size' => '40', 'color' => 'Broken White', 'stock' => 3],
        ]);

        // PRODUK 7: Dompet Seraphina Long Zip Wallet
        $p7 = Product::updateOrCreate(
            ['product_name' => 'Seraphina Long Zip Wallet'],
            [
                'id_category' => $catDompet->id_category,
                'price' => 139000,
                'stock' => 25,
                'sizes' => 'One Size',
                'colors' => 'Rose Pink, Burgundy, Hitam',
                'description' => 'Dompet panjang berresleting keliling dengan 12 slot kartu, 3 sekat uang tunai, dan 1 kantong koin.',
                'image_url' => 'assets/images/placeholder_wallet.png',
                'is_available' => true,
                'updated_at' => now(),
            ]
        );
        $this->seedVariants($p7, [
            ['sku' => 'TWL-DMP01-OS-RPK', 'size' => 'One Size', 'color' => 'Rose Pink', 'stock' => 10],
            ['sku' => 'TWL-DMP01-OS-BRG', 'size' => 'One Size', 'color' => 'Burgundy', 'stock' => 8],
            ['sku' => 'TWL-DMP01-OS-BLK', 'size' => 'One Size', 'color' => 'Hitam', 'stock' => 7],
        ]);

        // PRODUK 8: Dompet Mini Folded Card Wallet
        $p8 = Product::updateOrCreate(
            ['product_name' => 'Mini Folded Card Wallet'],
            [
                'id_category' => $catDompet->id_category,
                'price' => 89000,
                'stock' => 15,
                'sizes' => 'One Size',
                'colors' => 'Dusty Pink, Lilac, Hitam',
                'description' => 'Dompet lipat mini ringkas berukuran saku dengan slot kartu transparan.',
                'image_url' => 'assets/images/placeholder_wallet.png',
                'is_available' => true,
                'updated_at' => now(),
            ]
        );
        $this->seedVariants($p8, [
            ['sku' => 'TWL-DMP02-OS-DPK', 'size' => 'One Size', 'color' => 'Dusty Pink', 'stock' => 6],
            ['sku' => 'TWL-DMP02-OS-LLC', 'size' => 'One Size', 'color' => 'Lilac', 'stock' => 5],
            ['sku' => 'TWL-DMP02-OS-BLK', 'size' => 'One Size', 'color' => 'Hitam', 'stock' => 4],
        ]);
    }

    private function seedVariants(Product $product, array $variants): void
    {
        $totalStock = 0;
        foreach ($variants as $var) {
            ProductVariant::updateOrCreate(
                [
                    'id_product' => $product->id_product,
                    'sku' => $var['sku'],
                ],
                [
                    'size' => $var['size'],
                    'color' => $var['color'],
                    'stock' => $var['stock'],
                    'reserved_stock' => 0,
                    'is_active' => true,
                ]
            );
            $totalStock += $var['stock'];
        }

        // Sinkronisasi agregat cache stock
        $product->update(['stock' => $totalStock]);
    }
}
