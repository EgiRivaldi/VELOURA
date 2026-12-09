<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        if (!Schema::hasTable('carts')) {
            Schema::create('carts', function (Blueprint $table) {
                $table->integer('id_cart', true);
                $table->integer('id_user');
                $table->integer('id_product');
                $table->string('selected_size', 20);
                $table->string('selected_color', 50);
                $table->integer('quantity')->default(1);
                $table->dateTime('added_at')->nullable()->useCurrent();

                $table->index('id_user', 'id_user');
                $table->index('id_product', 'id_product');
                $table->foreign('id_user', 'carts_ibfk_1')
                    ->references('id_user')
                    ->on('users')
                    ->onDelete('cascade');
                $table->foreign('id_product', 'carts_ibfk_2')
                    ->references('id_product')
                    ->on('products')
                    ->onDelete('cascade');
            });
        }
    }

    public function down(): void
    {
        Schema::dropIfExists('carts');
    }
};
