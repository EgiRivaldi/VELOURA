<?php

namespace Tests\Feature;

use Illuminate\Foundation\Testing\DatabaseTransactions;
use Tests\TestCase;

class HealthAndSecurityTest extends TestCase
{
    use DatabaseTransactions;

    public function test_health_endpoint_returns_non_sensitive_ok_response(): void
    {
        $response = $this->getJson('/api/v1/health');

        $response->assertOk()
            ->assertJson([
                'success' => true,
                'status' => 'ok',
                'service' => 'veloura-api',
                'database' => 'connected',
            ])
            ->assertJsonStructure([
                'success',
                'status',
                'service',
                'database',
                'timestamp',
            ]);

        $payload = $response->json();
        $this->assertArrayNotHasKey('db_database', $payload);
        $this->assertArrayNotHasKey('db_password', $payload);
        $this->assertArrayNotHasKey('php_version', $payload);
        $this->assertArrayNotHasKey('laravel_version', $payload);
    }

    public function test_unauthenticated_api_request_without_json_header_returns_401_json(): void
    {
        $response = $this->get('/api/v1/auth/me');

        $response->assertStatus(401)
            ->assertJson([
                'success' => false,
            ]);
    }

    public function test_cors_allows_configured_local_origin_and_blocks_unknown_origin(): void
    {
        $allowedResponse = $this->withHeaders([
            'Origin' => 'http://localhost:8080',
        ])->getJson('/api/v1/health');

        $allowedResponse->assertOk();
        $this->assertSame(
            'http://localhost:8080',
            $allowedResponse->headers->get('Access-Control-Allow-Origin')
        );

        $blockedResponse = $this->withHeaders([
            'Origin' => 'https://untrusted.example',
        ])->getJson('/api/v1/health');

        $blockedResponse->assertOk();
        $this->assertNull($blockedResponse->headers->get('Access-Control-Allow-Origin'));
    }
}
