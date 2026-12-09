<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        if (!Schema::hasTable('orders')) {
            Schema::create('orders', function (Blueprint $table) {
                $table->integer('id_order', true);
                $table->string('invoice_number', 50)->unique('invoice_number');
                $table->integer('id_user');
                $table->integer('subtotal_price');
                $table->integer('admin_fee')->default(0);
                $table->integer('grand_total');
                $table->string('pickup_code', 15)->nullable()->unique('pickup_code');
                $table->string('order_status', 30)->default('Menunggu Pembayaran');
                $table->integer('handled_by_admin')->nullable();
                $table->dateTime('order_date')->nullable()->useCurrent();
                $table->dateTime('picked_up_at')->nullable();

                $table->index('id_user', 'id_user');
                $table->index('handled_by_admin', 'handled_by_admin');
                $table->foreign('id_user', 'orders_ibfk_1')
                    ->references('id_user')
                    ->on('users')
                    ->onDelete('cascade');
                $table->foreign('handled_by_admin', 'orders_ibfk_2')
                    ->references('id_user')
                    ->on('users')
                    ->onDelete('set null');
            });
        }
    }

    public function down(): void
    {
        Schema::dropIfExists('orders');
    }
};
