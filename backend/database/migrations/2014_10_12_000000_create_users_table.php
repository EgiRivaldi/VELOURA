<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    /**
     * Run the migrations.
     *
     * @return void
     */
    public function up()
    {
        if (!Schema::hasTable('users')) {
            Schema::create('users', function (Blueprint $table) {
                $table->integer('id_user', true);
                $table->string('auth_provider', 20)->default('manual');
                $table->string('provider_uid', 150)->nullable()->unique('provider_uid');
                $table->string('username', 50)->nullable()->unique('username');
                $table->string('email', 100)->nullable()->unique('email');
                $table->string('phone_number', 20)->nullable()->unique('phone_number');
                $table->string('password', 255)->nullable();
                $table->string('full_name', 100);
                $table->string('role', 20)->default('customer');
                $table->text('profile_photo')->nullable();
                $table->string('instagram_url', 150)->nullable();
                $table->string('tiktok_url', 150)->nullable();
                $table->string('facebook_url', 150)->nullable();
                $table->text('bio')->nullable();
                $table->integer('created_by')->nullable();
                $table->dateTime('created_at')->nullable()->useCurrent();

                $table->index('created_by', 'created_by');
                $table->foreign('created_by', 'users_ibfk_1')
                    ->references('id_user')
                    ->on('users')
                    ->onDelete('set null');
            });
        }
    }

    /**
     * Reverse the migrations.
     *
     * @return void
     */
    public function down()
    {
        Schema::dropIfExists('users');
    }
};
