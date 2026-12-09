<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        if (Schema::hasTable('products')) {
            Schema::table('products', function (Blueprint $table) {
                if (!Schema::hasColumn('products', 'original_price')) {
                    $table->integer('original_price')->nullable()->after('price');
                }
                if (!Schema::hasColumn('products', 'created_at')) {
                    $table->dateTime('created_at')->nullable()->useCurrent()->after('is_available');
                }
            });
        }

        if (!Schema::hasTable('stock_adjustments')) {
            Schema::create('stock_adjustments', function (Blueprint $table) {
                $table->bigIncrements('id_adjustment');
                $table->integer('id_product');
                $table->unsignedInteger('id_variant');
                $table->integer('adjusted_by')->nullable();
                $table->unsignedInteger('previous_stock');
                $table->unsignedInteger('new_stock');
                $table->integer('delta');
                $table->string('reason', 255);
                $table->timestamp('created_at')->useCurrent();

                $table->index('id_product', 'idx_stock_adj_product');
                $table->index('id_variant', 'idx_stock_adj_variant');
                $table->index('adjusted_by', 'idx_stock_adj_user');
                $table->index('created_at', 'idx_stock_adj_created');

                $table->foreign('id_product', 'fk_stock_adj_product')
                    ->references('id_product')
                    ->on('products')
                    ->onDelete('cascade');

                $table->foreign('id_variant', 'fk_stock_adj_variant')
                    ->references('id_variant')
                    ->on('product_variants')
                    ->onDelete('cascade');

                $table->foreign('adjusted_by', 'fk_stock_adj_user')
                    ->references('id_user')
                    ->on('users')
                    ->onDelete('set null');
            });
        }
    }

    public function down(): void
    {
        Schema::dropIfExists('stock_adjustments');

        if (Schema::hasTable('products')) {
            Schema::table('products', function (Blueprint $table) {
                if (Schema::hasColumn('products', 'original_price')) {
                    $table->dropColumn('original_price');
                }
                if (Schema::hasColumn('products', 'created_at')) {
                    $table->dropColumn('created_at');
                }
            });
        }
    }
};
