<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        if (Schema::hasTable('payments')) {
            Schema::table('payments', function (Blueprint $table) {
                if (!Schema::hasColumn('payments', 'attempt_status')) {
                    $table->string('attempt_status', 30)->default('creating')->after('is_active_attempt');
                }
                if (!Schema::hasColumn('payments', 'gateway_status')) {
                    $table->string('gateway_status', 40)->nullable()->after('payment_status');
                }
                if (!Schema::hasColumn('payments', 'fraud_status')) {
                    $table->string('fraud_status', 30)->nullable()->after('gateway_status');
                }
                if (!Schema::hasColumn('payments', 'acquirer')) {
                    $table->string('acquirer', 30)->default('gopay')->after('payment_type');
                }
                if (!Schema::hasColumn('payments', 'qr_image_url')) {
                    $table->text('qr_image_url')->nullable()->after('payment_code');
                }
                if (!Schema::hasColumn('payments', 'qr_string')) {
                    $table->text('qr_string')->nullable()->after('qr_image_url');
                }
                if (!Schema::hasColumn('payments', 'last_status_checked_at')) {
                    $table->dateTime('last_status_checked_at')->nullable()->after('settled_at');
                }
                if (!Schema::hasColumn('payments', 'reconciliation_status')) {
                    $table->string('reconciliation_status', 30)->default('none')->after('last_status_checked_at');
                }
                if (!Schema::hasColumn('payments', 'reconciliation_notes')) {
                    $table->string('reconciliation_notes', 500)->nullable()->after('reconciliation_status');
                }
                if (!Schema::hasColumn('payments', 'status_check_attempts')) {
                    $table->unsignedInteger('status_check_attempts')->default(0)->after('reconciliation_notes');
                }
                if (!Schema::hasColumn('payments', 'inventory_committed_at')) {
                    $table->dateTime('inventory_committed_at')->nullable()->after('status_check_attempts');
                }
                if (!Schema::hasColumn('payments', 'active_order_lock')) {
                    // Unik saat attempt aktif (diisi id_order); NULL saat attempt terminal.
                    // Menjamin satu order tidak pernah memiliki dua payment attempt aktif bersamaan.
                    $table->integer('active_order_lock')->nullable()->unique('uk_payments_active_order_lock')->after('id_order');
                }
            });

            if (!$this->indexExists('payments', 'idx_payments_attempt_reconcile')) {
                Schema::table('payments', function (Blueprint $table) {
                    $table->index(['attempt_status', 'reconciliation_status'], 'idx_payments_attempt_reconcile');
                });
            }
        }

        if (!Schema::hasTable('payment_events')) {
            Schema::create('payment_events', function (Blueprint $table) {
                $table->bigIncrements('id_payment_event');
                $table->integer('id_payment')->nullable();
                $table->integer('id_order')->nullable();
                $table->string('source', 30); // charge, poll, webhook, reconcile, cancel, expire, stock_commit
                $table->string('event_key', 120)->nullable()->unique('uk_payment_events_key');
                $table->string('gateway_order_id', 100)->nullable();
                $table->string('gateway_transaction_id', 100)->nullable();
                $table->string('gateway_status', 40)->nullable();
                $table->string('status_code', 10)->nullable();
                $table->string('gross_amount', 30)->nullable();
                $table->boolean('signature_valid')->nullable();
                $table->string('processing_status', 30)->default('received');
                $table->string('notes', 500)->nullable();
                $table->timestamp('created_at')->useCurrent();
                $table->timestamp('processed_at')->nullable();

                $table->index('id_payment', 'idx_pe_payment');
                $table->index('id_order', 'idx_pe_order');
                $table->index('gateway_order_id', 'idx_pe_gw_order');
                $table->index(['source', 'processing_status'], 'idx_pe_source_status');

                $table->foreign('id_payment', 'fk_pe_payment')
                    ->references('id_payment')
                    ->on('payments')
                    ->onDelete('set null');

                $table->foreign('id_order', 'fk_pe_order')
                    ->references('id_order')
                    ->on('orders')
                    ->onDelete('set null');
            });
        }
    }

    public function down(): void
    {
        Schema::dropIfExists('payment_events');
    }

    private function indexExists(string $table, string $indexName): bool
    {
        $rows = DB::select("SHOW INDEX FROM `{$table}` WHERE Key_name = ?", [$indexName]);
        return !empty($rows);
    }
};
