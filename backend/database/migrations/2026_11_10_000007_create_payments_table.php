<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        if (!Schema::hasTable('payments')) {
            Schema::create('payments', function (Blueprint $table) {
                $table->integer('id_payment', true);
                $table->integer('id_order');
                $table->integer('id_payment_method');
                $table->string('payment_code', 255);
                $table->text('proof_image_url')->nullable();
                $table->integer('amount_to_pay');
                $table->string('payment_status', 30)->default('Unpaid');
                $table->dateTime('paid_at')->nullable();
                $table->dateTime('expired_at');

                $table->index('id_order', 'id_order');
                $table->index('id_payment_method', 'id_payment_method');
                $table->foreign('id_order', 'payments_ibfk_1')
                    ->references('id_order')
                    ->on('orders')
                    ->onDelete('cascade');
                $table->foreign('id_payment_method', 'payments_ibfk_2')
                    ->references('id_payment_method')
                    ->on('payment_methods')
                    ->onDelete('cascade');
            });
        }
    }

    public function down(): void
    {
        Schema::dropIfExists('payments');
    }
};
