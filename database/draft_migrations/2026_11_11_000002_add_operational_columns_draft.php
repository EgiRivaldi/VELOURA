<?php
/*
|--------------------------------------------------------------------------
| DRAFT MIGRATION - DO NOT EXECUTE AUTOMATICALLY (TAHAP 4A REVISI)
|--------------------------------------------------------------------------
| File ini disiapkan sebagai rancangan migrasi Laravel untuk penambahan
| kolom-kolom operasional Click & Collect pada tabel orders, payments,
| dan notifications.
| CATATAN REVISI: Kolom payments.expired_at SUDAH TERSEDIA di basis data,
| sehingga orders.expired_at DITIADAKAN untuk mencegah redundansi.
*/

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
        // 1. Penyempurnaan tabel orders (tanpa expired_at)
        Schema::table('orders', function (Blueprint $table) {
            if (!Schema::hasColumn('orders', 'notes')) {
                $table->string('notes', 255)->nullable()->after('handled_by_admin');
            }
            if (!Schema::hasColumn('orders', 'cancel_reason')) {
                $table->string('cancel_reason', 255)->nullable()->after('notes');
            }
            if (!Schema::hasColumn('orders', 'ready_at')) {
                $table->dateTime('ready_at')->nullable()->after('order_date');
            }
        });

        // 2. Penyempurnaan tabel payments
        Schema::table('payments', function (Blueprint $table) {
            if (!Schema::hasColumn('payments', 'gateway_ref')) {
                $table->string('gateway_ref', 100)->nullable()->after('payment_status');
            }
            if (!Schema::hasColumn('payments', 'idempotency_key')) {
                $table->string('idempotency_key', 64)->nullable()->unique('uk_payments_idempotency')->after('gateway_ref');
            }
        });

        // 3. Penyempurnaan tabel notifications
        Schema::table('notifications', function (Blueprint $table) {
            if (!Schema::hasColumn('notifications', 'type')) {
                $table->string('type', 50)->default('general')->after('id_user')->index('idx_notifications_type');
            }
            if (!Schema::hasColumn('notifications', 'related_order_id')) {
                $table->integer('related_order_id')->nullable()->after('type');
                $table->foreign('related_order_id', 'fk_notifications_order')
                      ->references('id_order')
                      ->on('orders')
                      ->onDelete('set null');
            }
            if (!Schema::hasColumn('notifications', 'event_key')) {
                $table->string('event_key', 100)->nullable()->unique('uk_notifications_event')->after('related_order_id');
            }
        });
    }

    /**
     * Reverse the migrations.
     */
    public function down(): void
    {
        Schema::table('notifications', function (Blueprint $table) {
            if (Schema::hasColumn('notifications', 'related_order_id')) {
                $table->dropForeign('fk_notifications_order');
                $table->dropColumn('related_order_id');
            }
            if (Schema::hasColumn('notifications', 'event_key')) {
                $table->dropUnique('uk_notifications_event');
                $table->dropColumn('event_key');
            }
            if (Schema::hasColumn('notifications', 'type')) {
                $table->dropColumn('type');
            }
        });

        Schema::table('payments', function (Blueprint $table) {
            if (Schema::hasColumn('payments', 'idempotency_key')) {
                $table->dropUnique('uk_payments_idempotency');
                $table->dropColumn('idempotency_key');
            }
            if (Schema::hasColumn('payments', 'gateway_ref')) {
                $table->dropColumn('gateway_ref');
            }
        });

        Schema::table('orders', function (Blueprint $table) {
            $table->dropColumn(['ready_at', 'cancel_reason', 'notes']);
        });
    }
};
