<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        if (Schema::hasTable('users')) {
            Schema::table('users', function (Blueprint $table) {
                if (!Schema::hasColumn('users', 'must_change_password')) {
                    $table->boolean('must_change_password')->default(false)->after('is_active');
                }
                if (!Schema::hasColumn('users', 'deactivated_at')) {
                    $table->dateTime('deactivated_at')->nullable()->after('must_change_password');
                }
                if (!Schema::hasColumn('users', 'deactivated_by')) {
                    $table->integer('deactivated_by')->nullable()->after('deactivated_at');
                }
            });
        }

        if (!Schema::hasTable('store_settings')) {
            Schema::create('store_settings', function (Blueprint $table) {
                $table->integer('id_setting', true);
                $table->string('store_name', 120)->default('VELOURA');
                $table->string('pickup_address', 500)->nullable();
                $table->string('contact_phone', 40)->nullable();
                $table->string('contact_email', 120)->nullable();
                $table->string('operating_hours', 200)->nullable();
                $table->text('pickup_instructions')->nullable();
                $table->integer('low_stock_threshold')->default(5);
                $table->integer('updated_by')->nullable();
                $table->dateTime('created_at')->nullable();
                $table->dateTime('updated_at')->nullable();
            });
        }

        if (!Schema::hasTable('admin_audit_logs')) {
            Schema::create('admin_audit_logs', function (Blueprint $table) {
                $table->integer('id_audit_log', true);
                $table->integer('actor_id');
                $table->string('actor_role', 30);
                $table->string('action', 60);
                $table->string('target_type', 40);
                $table->string('target_id', 60)->nullable();
                $table->string('summary', 255);
                $table->json('changes_json')->nullable();
                $table->string('ip_address', 45)->nullable();
                $table->dateTime('created_at')->nullable();

                $table->index('actor_id', 'idx_admin_audit_actor');
                $table->index('action', 'idx_admin_audit_action');
                $table->index('created_at', 'idx_admin_audit_created');
            });
        }
    }

    public function down(): void
    {
        Schema::dropIfExists('admin_audit_logs');
        Schema::dropIfExists('store_settings');

        if (Schema::hasTable('users')) {
            Schema::table('users', function (Blueprint $table) {
                if (Schema::hasColumn('users', 'deactivated_by')) {
                    $table->dropColumn('deactivated_by');
                }
                if (Schema::hasColumn('users', 'deactivated_at')) {
                    $table->dropColumn('deactivated_at');
                }
                if (Schema::hasColumn('users', 'must_change_password')) {
                    $table->dropColumn('must_change_password');
                }
            });
        }
    }
};
