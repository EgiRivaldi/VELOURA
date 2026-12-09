<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        if (!Schema::hasTable('payment_methods')) {
            Schema::create('payment_methods', function (Blueprint $table) {
                $table->integer('id_payment_method', true);
                $table->string('method_name', 50);
                $table->string('method_type', 30);
                $table->string('bank_code', 20)->nullable();
                $table->integer('admin_fee')->default(0);
                $table->string('logo_url', 255)->nullable();
                $table->boolean('is_active')->default(true);
            });
        }
    }

    public function down(): void
    {
        Schema::dropIfExists('payment_methods');
    }
};
