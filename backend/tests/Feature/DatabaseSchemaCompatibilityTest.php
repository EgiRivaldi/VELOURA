<?php

namespace Tests\Feature;

use Illuminate\Foundation\Testing\DatabaseTransactions;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;
use Tests\TestCase;

class DatabaseSchemaCompatibilityTest extends TestCase
{
    use DatabaseTransactions;

    public function test_testing_environment_uses_isolated_mariadb_test_database(): void
    {
        $database = DB::getDatabaseName();

        $this->assertSame('mysql', DB::getDriverName());
        $this->assertSame('db_veloura_test', $database);
        $this->assertNotSame('db_twinslady_dev', $database);
        $this->assertNotSame('db_twinslady', $database);

        $ping = DB::select('SELECT 1 AS ok');
        $this->assertSame(1, (int) $ping[0]->ok);
    }

    public function test_all_required_domain_and_sanctum_tables_exist(): void
    {
        $requiredTables = [
            'users',
            'categories',
            'products',
            'product_variants',
            'carts',
            'orders',
            'order_items',
            'payment_methods',
            'payments',
            'notifications',
            'personal_access_tokens',
        ];

        foreach ($requiredTables as $table) {
            $this->assertTrue(
                Schema::hasTable($table),
                "Expected table '{$table}' to exist in db_veloura_test."
            );
        }
    }

    public function test_operational_columns_and_primary_keys_match_veloura_schema(): void
    {
        $this->assertTrue(Schema::hasColumns('users', [
            'id_user',
            'auth_provider',
            'provider_uid',
            'username',
            'email',
            'phone_number',
            'password',
            'full_name',
            'role',
            'created_by',
            'created_at',
        ]));

        $this->assertTrue(Schema::hasColumns('product_variants', [
            'id_variant',
            'id_product',
            'sku',
            'size',
            'color',
            'stock',
            'reserved_stock',
            'is_active',
        ]));

        $this->assertTrue(Schema::hasColumns('orders', [
            'id_order',
            'invoice_number',
            'pickup_code',
            'order_status',
            'notes',
            'cancel_reason',
            'ready_at',
            'picked_up_at',
        ]));

        $this->assertTrue(Schema::hasColumns('payments', [
            'id_payment',
            'id_order',
            'id_payment_method',
            'payment_status',
            'gateway_ref',
            'idempotency_key',
            'expired_at',
        ]));

        $this->assertTrue(Schema::hasColumns('carts', ['id_cart', 'id_product', 'id_variant']));
        $this->assertTrue(Schema::hasColumns('order_items', ['id_order_item', 'id_product', 'id_variant']));
        $this->assertTrue(Schema::hasColumns('notifications', ['id_notification', 'type', 'related_order_id', 'event_key']));
        $this->assertTrue(Schema::hasColumns('personal_access_tokens', ['id', 'tokenable_type', 'tokenable_id', 'token', 'last_used_at', 'expires_at']));
    }
}
