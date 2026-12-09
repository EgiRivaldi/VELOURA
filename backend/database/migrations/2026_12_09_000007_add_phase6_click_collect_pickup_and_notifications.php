<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        if (Schema::hasTable('orders')) {
            Schema::table('orders', function (Blueprint $table) {
                if (!Schema::hasColumn('orders', 'pickup_code_hash')) {
                    $table->string('pickup_code_hash', 64)->nullable()->unique('uq_orders_pickup_code_hash')->after('pickup_code');
                }
                if (!Schema::hasColumn('orders', 'pickup_code_encrypted')) {
                    $table->text('pickup_code_encrypted')->nullable()->after('pickup_code_hash');
                }
                if (!Schema::hasColumn('orders', 'pickup_code_issued_at')) {
                    $table->dateTime('pickup_code_issued_at')->nullable()->after('pickup_code_encrypted');
                }
                if (!Schema::hasColumn('orders', 'pickup_code_redeemed_at')) {
                    $table->dateTime('pickup_code_redeemed_at')->nullable()->after('pickup_code_issued_at');
                }
                if (!Schema::hasColumn('orders', 'prepared_by_admin')) {
                    $table->integer('prepared_by_admin')->nullable()->after('handled_by_admin');
                    $table->index('prepared_by_admin', 'idx_orders_prepared_by_admin');
                }
                if (!Schema::hasColumn('orders', 'handed_over_by_admin')) {
                    $table->integer('handed_over_by_admin')->nullable()->after('prepared_by_admin');
                    $table->index('handed_over_by_admin', 'idx_orders_handed_over_by_admin');
                }
            });
        }

        if (Schema::hasTable('notifications')) {
            Schema::table('notifications', function (Blueprint $table) {
                if (!Schema::hasColumn('notifications', 'read_at')) {
                    $table->dateTime('read_at')->nullable()->after('is_read');
                }
            });
        }

        if (!Schema::hasTable('order_fulfillment_events')) {
            Schema::create('order_fulfillment_events', function (Blueprint $table) {
                $table->integer('id_event', true);
                $table->integer('id_order');
                $table->integer('actor_id')->nullable();
                $table->string('actor_role', 30)->nullable();
                $table->string('action', 40);
                $table->string('from_status', 30)->nullable();
                $table->string('to_status', 30)->nullable();
                $table->string('notes', 255)->nullable();
                $table->dateTime('created_at')->nullable();

                $table->index('id_order', 'idx_fulfillment_events_order');
                $table->index('action', 'idx_fulfillment_events_action');
                $table->foreign('id_order', 'fk_fulfillment_events_order')
                    ->references('id_order')
                    ->on('orders')
                    ->onDelete('cascade');
            });
        }
    }

    public function down(): void
    {
        Schema::dropIfExists('order_fulfillment_events');

        if (Schema::hasTable('notifications') && Schema::hasColumn('notifications', 'read_at')) {
            Schema::table('notifications', function (Blueprint $table) {
                $table->dropColumn('read_at');
            });
        }

        if (Schema::hasTable('orders')) {
            Schema::table('orders', function (Blueprint $table) {
                if (Schema::hasColumn('orders', 'handed_over_by_admin')) {
                    $table->dropIndex('idx_orders_handed_over_by_admin');
                    $table->dropColumn('handed_over_by_admin');
                }
                if (Schema::hasColumn('orders', 'prepared_by_admin')) {
                    $table->dropIndex('idx_orders_prepared_by_admin');
                    $table->dropColumn('prepared_by_admin');
                }
                if (Schema::hasColumn('orders', 'pickup_code_redeemed_at')) {
                    $table->dropColumn('pickup_code_redeemed_at');
                }
                if (Schema::hasColumn('orders', 'pickup_code_issued_at')) {
                    $table->dropColumn('pickup_code_issued_at');
                }
                if (Schema::hasColumn('orders', 'pickup_code_encrypted')) {
                    $table->dropColumn('pickup_code_encrypted');
                }
                if (Schema::hasColumn('orders', 'pickup_code_hash')) {
                    $table->dropUnique('uq_orders_pickup_code_hash');
                    $table->dropColumn('pickup_code_hash');
                }
            });
        }
    }
};
