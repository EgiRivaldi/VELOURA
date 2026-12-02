<?php
/*
|--------------------------------------------------------------------------
| DRAFT MIGRATION - DO NOT EXECUTE AUTOMATICALLY (TAHAP 4A)
|--------------------------------------------------------------------------
| File ini disiapkan sebagai rancangan migrasi Laravel untuk penambahan
| tabel product_variants sebagai Single Source of Truth stok.
| Migrasi ini bersifat non-destruktif dan belum dijalankan pada database.
*/

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    /**
     * Run the migrations.
     */
    public function up(): void
    {
        if (!Schema::hasTable('product_variants')) {
            Schema::create('product_variants', function (Blueprint $table) {
                $table->increments('id_variant');
                $table->unsignedInteger('id_product');
                $table->string('sku', 64)->unique('uk_sku');
                $table->string('size', 32)->default('One Size');
                $table->string('color', 50)->default('Default');
                $table->unsignedInteger('stock')->default(0);
                $table->unsignedInteger('reserved_stock')->default(0);
                $table->boolean('is_active')->default(true);
                $table->timestamp('created_at')->useCurrent();
                $table->timestamp('updated_at')->useCurrent()->useCurrentOnUpdate();

                // Unique constraint untuk mencegah duplikasi varian pada satu produk
                $table->unique(['id_product', 'size', 'color'], 'uk_product_size_color');
                $table->index('id_product', 'idx_variants_product');

                // Relasi ke tabel master products
                $table->foreign('id_product', 'fk_variants_product')
                      ->references('id_product')
                      ->on('products')
                      ->onDelete('cascade');
            });
        }
    }

    /**
     * Reverse the migrations.
     */
    public function down(): void
    {
        Schema::dropIfExists('product_variants');
    }
};

