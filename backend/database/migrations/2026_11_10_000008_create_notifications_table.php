<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        if (!Schema::hasTable('notifications')) {
            Schema::create('notifications', function (Blueprint $table) {
                $table->integer('id_notification', true);
                $table->integer('id_user');
                $table->string('title', 100);
                $table->text('message');
                $table->boolean('is_read')->default(false);
                $table->dateTime('created_at')->nullable()->useCurrent();

                $table->index('id_user', 'id_user');
                $table->foreign('id_user', 'notifications_ibfk_1')
                    ->references('id_user')
                    ->on('users')
                    ->onDelete('cascade');
            });
        }
    }

    public function down(): void
    {
        Schema::dropIfExists('notifications');
    }
};
