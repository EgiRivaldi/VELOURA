<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        if (Schema::hasTable('orders') && !$this->indexExists('orders', 'idx_orders_status')) {
            Schema::table('orders', function (Blueprint $table) {
                $table->index('order_status', 'idx_orders_status');
            });
        }

        if (Schema::hasTable('payments') && !$this->indexExists('payments', 'idx_payments_status')) {
            Schema::table('payments', function (Blueprint $table) {
                $table->index('payment_status', 'idx_payments_status');
            });
        }

        if (Schema::hasTable('notifications') && !$this->indexExists('notifications', 'idx_notifications_user_read')) {
            Schema::table('notifications', function (Blueprint $table) {
                $table->index(['id_user', 'is_read'], 'idx_notifications_user_read');
            });
        }
    }

    public function down(): void
    {
        if (Schema::hasTable('notifications') && $this->indexExists('notifications', 'idx_notifications_user_read')) {
            Schema::table('notifications', function (Blueprint $table) {
                $table->dropIndex('idx_notifications_user_read');
            });
        }

        if (Schema::hasTable('payments') && $this->indexExists('payments', 'idx_payments_status')) {
            Schema::table('payments', function (Blueprint $table) {
                $table->dropIndex('idx_payments_status');
            });
        }

        if (Schema::hasTable('orders') && $this->indexExists('orders', 'idx_orders_status')) {
            Schema::table('orders', function (Blueprint $table) {
                $table->dropIndex('idx_orders_status');
            });
        }
    }

    private function indexExists(string $table, string $indexName): bool
    {
        $driver = DB::getDriverName();

        if ($driver === 'mysql') {
            $database = DB::getDatabaseName();
            $rows = DB::select(
                'SELECT 1 FROM information_schema.STATISTICS WHERE TABLE_SCHEMA = ? AND TABLE_NAME = ? AND INDEX_NAME = ? LIMIT 1',
                [$database, $table, $indexName]
            );

            return !empty($rows);
        }

        if ($driver === 'sqlite') {
            $rows = DB::select("PRAGMA index_list('{$table}')");
            foreach ($rows as $row) {
                if (($row->name ?? null) === $indexName) {
                    return true;
                }
            }

            return false;
        }

        return false;
    }
};
