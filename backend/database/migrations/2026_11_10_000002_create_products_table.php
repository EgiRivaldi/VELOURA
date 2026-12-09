<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        if (!Schema::hasTable('products')) {
            Schema::create('products', function (Blueprint $table) {
                $table->integer('id_product', true);
                $table->integer('id_category');
                $table->string('product_name', 150);
                $table->integer('price');
                $table->integer('stock')->default(0);
                $table->string('sizes', 100);
                $table->string('colors', 100);
                $table->text('description')->nullable();
                $table->text('image_url')->nullable();
                $table->boolean('is_available')->default(true);
                $table->dateTime('updated_at')->nullable()->useCurrent()->useCurrentOnUpdate();

                $table->index('id_category', 'id_category');
                $table->foreign('id_category', 'products_ibfk_1')
                    ->references('id_category')
                    ->on('categories')
                    ->onDelete('cascade');
            });
        }
    }

    public function down(): void
    {
        Schema::dropIfExists('products');
    }
};
