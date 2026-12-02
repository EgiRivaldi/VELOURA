<?php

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
        // 1. Relasi id_variant pada tabel carts
        Schema::table('carts', function (Blueprint $table) {
            if (!Schema::hasColumn('carts', 'id_variant')) {
                $table->unsignedInteger('id_variant')->nullable()->after('id_product');
                $table->foreign('id_variant', 'fk_carts_variant')
                      ->references('id_variant')
                      ->on('product_variants')
                      ->onDelete('set null');
            }
        });

        // 2. Relasi id_variant pada tabel order_items
        Schema::table('order_items', function (Blueprint $table) {
            if (!Schema::hasColumn('order_items', 'id_variant')) {
                $table->unsignedInteger('id_variant')->nullable()->after('id_product');
                $table->foreign('id_variant', 'fk_order_items_variant')
                      ->references('id_variant')
                      ->on('product_variants')
                      ->onDelete('set null');
            }
        });
    }

    /**
     * Reverse the migrations.
     */
    public function down(): void
    {
        Schema::table('order_items', function (Blueprint $table) {
            if (Schema::hasColumn('order_items', 'id_variant')) {
                $table->dropForeign('fk_order_items_variant');
                $table->dropColumn('id_variant');
            }
        });

        Schema::table('carts', function (Blueprint $table) {
            if (Schema::hasColumn('carts', 'id_variant')) {
                $table->dropForeign('fk_carts_variant');
                $table->dropColumn('id_variant');
            }
        });
    }
};

