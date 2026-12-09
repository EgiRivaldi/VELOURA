<?php

namespace Tests;

use Illuminate\Foundation\Testing\TestCase as BaseTestCase;
use RuntimeException;

abstract class TestCase extends BaseTestCase
{
    use CreatesApplication;

    protected function setUp(): void
    {
        parent::setUp();

        $connection = (string) config('database.default');
        $database = (string) config("database.connections.{$connection}.database");

        $isSafeTestDb = $database === ':memory:' || str_ends_with($database, '_test');

        if (!$isSafeTestDb || in_array($database, ['db_twinslady', 'db_twinslady_dev', 'db_veloura', 'db_veloura_dev'], true)) {
            throw new RuntimeException(
                "Unsafe test database detected ('{$database}'). Tests must only run against an isolated *_test or :memory: database."
            );
        }
    }
}
