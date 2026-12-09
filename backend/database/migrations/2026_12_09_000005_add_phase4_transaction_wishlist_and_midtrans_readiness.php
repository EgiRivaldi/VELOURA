<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        // 1. Tabel wishlists (Customer -> Product)
        if (!Schema::hasTable('wishlists')) {
            Schema::create('wishlists', function (Blueprint $table) {
                $table->bigIncrements('id_wishlist');
                $table->integer('id_user');
                $table->integer('id_product');
                $table->timestamp('created_at')->useCurrent();

                $table->unique(['id_user', 'id_product'], 'uk_wishlist_user_product');
                $table->index('id_user', 'idx_wishlist_user');
                $table->index('id_product', 'idx_wishlist_product');

                $table->foreign('id_user', 'fk_wishlist_user')
                    ->references('id_user')
                    ->on('users')
                    ->onDelete('cascade');

                $table->foreign('id_product', 'fk_wishlist_product')
                    ->references('id_product')
                    ->on('products')
                    ->onDelete('cascade');
            });
        }

        // 2. Tabel invoice_sequences untuk nomor invoice VLR-YYYYMMDD-NNNNNN bebas race condition
        if (!Schema::hasTable('invoice_sequences')) {
            Schema::create('invoice_sequences', function (Blueprint $table) {
                $table->date('sequence_date')->primary();
                $table->unsignedInteger('last_number')->default(0);
                $table->timestamp('updated_at')->nullable();
            });
        }

        // 3. Kolom & unique index non-destruktif pada carts
        if (Schema::hasTable('carts')) {
            Schema::table('carts', function (Blueprint $table) {
                if (!Schema::hasColumn('carts', 'unit_price_snapshot')) {
                    $table->integer('unit_price_snapshot')->nullable()->after('quantity');
                }
                if (!Schema::hasColumn('carts', 'updated_at')) {
                    $table->dateTime('updated_at')->nullable()->after('added_at');
                }
            });

            if (!$this->indexExists('carts', 'uk_carts_user_variant')) {
                Schema::table('carts', function (Blueprint $table) {
                    $table->unique(['id_user', 'id_variant'], 'uk_carts_user_variant');
                });
            }
        }

        // 4. Kolom status terpisah, reservasi, & idempotency pada orders
        if (Schema::hasTable('orders')) {
            Schema::table('orders', function (Blueprint $table) {
                if (!Schema::hasColumn('orders', 'discount_total')) {
                    $table->integer('discount_total')->default(0)->after('subtotal_price');
                }
                if (!Schema::hasColumn('orders', 'payment_status')) {
                    $table->string('payment_status', 30)->default('unpaid')->after('order_status');
                }
                if (!Schema::hasColumn('orders', 'reservation_status')) {
                    $table->string('reservation_status', 30)->default('reserved')->after('payment_status');
                }
                if (!Schema::hasColumn('orders', 'reservation_expires_at')) {
                    $table->dateTime('reservation_expires_at')->nullable()->after('reservation_status');
                }
                if (!Schema::hasColumn('orders', 'cancelled_at')) {
                    $table->dateTime('cancelled_at')->nullable()->after('cancel_reason');
                }
                if (!Schema::hasColumn('orders', 'expired_at')) {
                    $table->dateTime('expired_at')->nullable()->after('cancelled_at');
                }
                if (!Schema::hasColumn('orders', 'idempotency_key')) {
                    $table->string('idempotency_key', 100)->nullable()->after('expired_at');
                }
                if (!Schema::hasColumn('orders', 'idempotency_fingerprint')) {
                    $table->string('idempotency_fingerprint', 64)->nullable()->after('idempotency_key');
                }
            });

            if (!$this->indexExists('orders', 'idx_orders_payment_status')) {
                Schema::table('orders', function (Blueprint $table) {
                    $table->index('payment_status', 'idx_orders_payment_status');
                });
            }
            if (!$this->indexExists('orders', 'idx_orders_reservation_exp')) {
                Schema::table('orders', function (Blueprint $table) {
                    $table->index(['reservation_status', 'reservation_expires_at'], 'idx_orders_reservation_exp');
                });
            }
            if (!$this->indexExists('orders', 'uk_orders_user_idempotency')) {
                Schema::table('orders', function (Blueprint $table) {
                    $table->unique(['id_user', 'idempotency_key'], 'uk_orders_user_idempotency');
                });
            }
        }

        // 5. Kolom snapshot produk & varian pada order_items untuk integritas riwayat transaksi
        if (Schema::hasTable('order_items')) {
            Schema::table('order_items', function (Blueprint $table) {
                if (!Schema::hasColumn('order_items', 'product_name_snapshot')) {
                    $table->string('product_name_snapshot', 150)->nullable()->after('id_variant');
                }
                if (!Schema::hasColumn('order_items', 'product_image_snapshot')) {
                    $table->text('product_image_snapshot')->nullable()->after('product_name_snapshot');
                }
                if (!Schema::hasColumn('order_items', 'variant_sku_snapshot')) {
                    $table->string('variant_sku_snapshot', 64)->nullable()->after('product_image_snapshot');
                }
                if (!Schema::hasColumn('order_items', 'original_price_snapshot')) {
                    $table->integer('original_price_snapshot')->nullable()->after('price_at_purchase');
                }
                if (!Schema::hasColumn('order_items', 'line_total')) {
                    $table->integer('line_total')->nullable()->after('original_price_snapshot');
                }
            });
        }

        // 6. Kesiapan schema pembayaran Midtrans Core API QRIS pada tabel payments
        if (Schema::hasTable('payments')) {
            Schema::table('payments', function (Blueprint $table) {
                if (!Schema::hasColumn('payments', 'gateway_provider')) {
                    $table->string('gateway_provider', 30)->default('midtrans')->after('id_payment_method');
                }
                if (!Schema::hasColumn('payments', 'gateway_environment')) {
                    $table->string('gateway_environment', 20)->default('sandbox')->after('gateway_provider');
                }
                if (!Schema::hasColumn('payments', 'external_order_id')) {
                    $table->string('external_order_id', 100)->nullable()->unique('uk_payments_external_order')->after('gateway_environment');
                }
                if (!Schema::hasColumn('payments', 'external_transaction_id')) {
                    $table->string('external_transaction_id', 100)->nullable()->unique('uk_payments_external_tx')->after('external_order_id');
                }
                if (!Schema::hasColumn('payments', 'payment_type')) {
                    $table->string('payment_type', 30)->default('qris')->after('external_transaction_id');
                }
                if (!Schema::hasColumn('payments', 'currency')) {
                    $table->string('currency', 10)->default('IDR')->after('amount_to_pay');
                }
                if (!Schema::hasColumn('payments', 'attempt_number')) {
                    $table->unsignedInteger('attempt_number')->default(1)->after('currency');
                }
                if (!Schema::hasColumn('payments', 'is_active_attempt')) {
                    $table->boolean('is_active_attempt')->default(true)->after('attempt_number');
                }
                if (!Schema::hasColumn('payments', 'settled_at')) {
                    $table->dateTime('settled_at')->nullable()->after('paid_at');
                }
                if (!Schema::hasColumn('payments', 'gateway_event_ref')) {
                    $table->string('gateway_event_ref', 120)->nullable()->after('gateway_ref');
                }
                if (!Schema::hasColumn('payments', 'created_at')) {
                    $table->timestamp('created_at')->nullable();
                }
                if (!Schema::hasColumn('payments', 'updated_at')) {
                    $table->timestamp('updated_at')->nullable();
                }
            });
        }

        // 7. Penyesuaian non-destruktif payment_methods: hanya QRIS aktif dengan admin_fee = 0
        if (Schema::hasTable('payment_methods')) {
            DB::table('payment_methods')
                ->where('method_type', 'qris')
                ->update([
                    'method_name' => 'QRIS',
                    'admin_fee' => 0,
                    'is_active' => 1,
                ]);

            DB::table('payment_methods')
                ->where('method_type', '!=', 'qris')
                ->update(['is_active' => 0]);
        }
    }

    public function down(): void
    {
        Schema::dropIfExists('wishlists');
        Schema::dropIfExists('invoice_sequences');
    }

    private function indexExists(string $table, string $indexName): bool
    {
        $rows = DB::select("SHOW INDEX FROM `{$table}` WHERE Key_name = ?", [$indexName]);
        return !empty($rows);
    }
};
