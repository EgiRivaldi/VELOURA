<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        if (!Schema::hasTable('order_items')) {
            Schema::create('order_items', function (Blueprint $table) {
                $table->integer('id_order_item', true);
                $table->integer('id_order');
                $table->integer('id_product');
                $table->string('selected_size', 20);
                $table->string('selected_color', 50);
                $table->integer('quantity');
                $table->integer('price_at_purchase');

                $table->index('id_order', 'id_order');
                $table->index('id_product', 'id_product');
                $table->foreign('id_order', 'order_items_ibfk_1')
                    ->references('id_order')
                    ->on('orders')
                    ->onDelete('cascade');
                $table->foreign('id_product', 'order_items_ibfk_2')
                    ->references('id_product')
                    ->on('products')
                    ->onDelete('cascade');
            });
        }
    }

    public function down(): void
    {
        Schema::dropIfExists('order_items');
    }
};
