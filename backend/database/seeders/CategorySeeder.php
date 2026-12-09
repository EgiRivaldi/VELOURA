<?php

namespace Database\Seeders;

use App\Models\Category;
use Illuminate\Database\Seeder;

class CategorySeeder extends Seeder
{
    /**
     * Seeder kategori utama VELOURA secara idempotent.
     * Tidak membuat produk atau transaksi demo.
     */
    public function run(): void
    {
        $coreCategories = [
            [
                'category_name' => 'Tas',
                'icon_url' => 'assets/icons/bag.svg',
                'description' => 'Koleksi tas wanita elegan mulai dari shoulder bag, tote bag, hingga mini backpack.',
            ],
            [
                'category_name' => 'Sepatu',
                'icon_url' => 'assets/icons/shoes.svg',
                'description' => 'Sepatu wanita berkualitas: heels, loafers, dan flat shoes yang nyaman dan stylish.',
            ],
            [
                'category_name' => 'Sandal',
                'icon_url' => 'assets/icons/sandals.svg',
                'description' => 'Sandal kasual, strappy sandals, dan platform wedges untuk aktivitas harian.',
            ],
            [
                'category_name' => 'Dompet',
                'icon_url' => 'assets/icons/wallet.svg',
                'description' => 'Dompet panjang, card wallet, dan koin pouch ringkas nan feminin.',
            ],
        ];

        foreach ($coreCategories as $cat) {
            Category::firstOrCreate(
                ['category_name' => $cat['category_name']],
                [
                    'icon_url' => $cat['icon_url'],
                    'description' => $cat['description'],
                ]
            );
        }
    }
}
