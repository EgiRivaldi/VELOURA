<?php

namespace Tests\Feature;

use App\Models\User;
use Illuminate\Foundation\Testing\DatabaseTransactions;
use Illuminate\Support\Facades\Hash;
use Tests\TestCase;

class AuthAndRoleAuthorizationTest extends TestCase
{
    use DatabaseTransactions;

    public function test_public_register_creates_customer_only_and_issues_sanctum_token(): void
    {
        $response = $this->postJson('/api/v1/auth/register', [
            'full_name' => 'Rina Customer',
            'email' => 'Rina.Customer@Example.Test',
            'password' => 'StrongPass123!',
            'password_confirmation' => 'StrongPass123!',
            'role' => 'super_admin', // Attempted privilege escalation must be ignored
        ]);

        $response->assertStatus(201)
            ->assertJson([
                'success' => true,
                'data' => [
                    'user' => [
                        'full_name' => 'Rina Customer',
                        'email' => 'rina.customer@example.test',
                        'role' => 'customer',
                    ],
                ],
            ])
            ->assertJsonStructure([
                'data' => ['user' => ['id_user'], 'token'],
            ]);

        $user = User::where('email', 'rina.customer@example.test')->first();
        $this->assertNotNull($user);
        $this->assertSame('customer', $user->role);
        $this->assertTrue(Hash::check('StrongPass123!', $user->password));
    }

    public function test_login_me_and_logout_lifecycle_with_sanctum(): void
    {
        $user = User::create([
            'full_name' => 'Aisyah Pelanggan',
            'username' => 'aisyah_test_user',
            'email' => 'aisyah.test@veloura.test',
            'password' => Hash::make('Customer123!'),
            'role' => 'customer',
            'auth_provider' => 'manual',
            'created_at' => now(),
        ]);

        // Wrong password rejected
        $this->postJson('/api/v1/auth/login', [
            'email' => 'aisyah.test@veloura.test',
            'password' => 'WrongPass999!',
        ])->assertStatus(401)
            ->assertJson(['success' => false]);

        // Valid login succeeds
        $loginResponse = $this->postJson('/api/v1/auth/login', [
            'email' => 'aisyah.test@veloura.test',
            'password' => 'Customer123!',
        ]);

        $loginResponse->assertOk()
            ->assertJson([
                'success' => true,
                'data' => [
                    'user' => [
                        'id_user' => $user->id_user,
                        'role' => 'customer',
                    ],
                ],
            ]);

        $token = $loginResponse->json('data.token');
        $this->assertNotEmpty($token);

        // /auth/me succeeds with token
        $this->withToken($token)
            ->getJson('/api/v1/auth/me')
            ->assertOk()
            ->assertJson([
                'success' => true,
                'data' => [
                    'user' => [
                        'id_user' => $user->id_user,
                        'email' => 'aisyah.test@veloura.test',
                    ],
                ],
            ]);

        // Logout revokes token from personal_access_tokens
        $this->assertSame(1, $user->tokens()->count());
        $this->withToken($token)
            ->postJson('/api/v1/auth/logout')
            ->assertOk()
            ->assertJson(['success' => true]);

        $this->assertSame(0, $user->tokens()->count());
    }

    public function test_login_rejects_passwordless_google_account_gracefully(): void
    {
        User::create([
            'full_name' => 'Google User',
            'email' => 'google.only@veloura.test',
            'password' => null,
            'role' => 'customer',
            'auth_provider' => 'google',
            'provider_uid' => 'firebase-uid-test-123',
            'created_at' => now(),
        ]);

        $this->postJson('/api/v1/auth/login', [
            'email' => 'google.only@veloura.test',
            'password' => 'AnyPassword123!',
        ])->assertStatus(401)
            ->assertJson(['success' => false]);
    }

    public function test_unauthenticated_requests_are_rejected_from_role_protected_endpoints(): void
    {
        $this->getJson('/api/v1/admin/ping')->assertStatus(401);
        $this->getJson('/api/v1/super-admin/ping')->assertStatus(401);
    }

    public function test_customer_cannot_access_admin_or_super_admin_endpoints(): void
    {
        $customer = User::create([
            'full_name' => 'Customer Role Test',
            'email' => 'role.customer@veloura.test',
            'password' => Hash::make('Pass1234!'),
            'role' => 'customer',
            'auth_provider' => 'manual',
            'created_at' => now(),
        ]);

        $customerToken = $customer->createToken('test', ['role:customer'])->plainTextToken;
        $this->withToken($customerToken)->getJson('/api/v1/admin/ping')->assertStatus(403);
        $this->withToken($customerToken)->getJson('/api/v1/super-admin/ping')->assertStatus(403);
    }

    public function test_admin_can_access_admin_endpoint_but_not_super_admin_endpoint(): void
    {
        $admin = User::create([
            'full_name' => 'Admin Role Test',
            'email' => 'role.admin@veloura.test',
            'password' => Hash::make('Pass1234!'),
            'role' => 'admin',
            'auth_provider' => 'manual',
            'created_at' => now(),
        ]);

        $adminToken = $admin->createToken('test', ['role:admin'])->plainTextToken;
        $this->withToken($adminToken)->getJson('/api/v1/admin/ping')->assertOk();
        $this->withToken($adminToken)->getJson('/api/v1/super-admin/ping')->assertStatus(403);
    }

    public function test_super_admin_can_access_both_admin_and_super_admin_endpoints(): void
    {
        $superAdmin = User::create([
            'full_name' => 'Super Admin Role Test',
            'email' => 'role.superadmin@veloura.test',
            'password' => Hash::make('Pass1234!'),
            'role' => 'super_admin',
            'auth_provider' => 'manual',
            'created_at' => now(),
        ]);

        $superAdminToken = $superAdmin->createToken('test', ['role:super_admin'])->plainTextToken;
        $this->withToken($superAdminToken)->getJson('/api/v1/admin/ping')->assertOk();
        $this->withToken($superAdminToken)->getJson('/api/v1/super-admin/ping')->assertOk();
    }

    public function test_expired_sanctum_token_is_rejected_with_401(): void
    {
        $user = User::create([
            'full_name' => 'Expired Token Test',
            'email' => 'expired.token@veloura.test',
            'password' => Hash::make('Pass1234!'),
            'role' => 'customer',
            'auth_provider' => 'manual',
            'created_at' => now(),
        ]);

        $expiredToken = $user->createToken('expired_test', ['role:customer'], now()->subMinute())->plainTextToken;

        $this->withToken($expiredToken)
            ->getJson('/api/v1/auth/me')
            ->assertStatus(401)
            ->assertJson(['success' => false]);
    }

    public function test_auth_login_endpoint_enforces_rate_limiting(): void
    {
        $payload = [
            'email' => 'ratelimit.test@veloura.test',
            'password' => 'WrongPass123!',
        ];

        for ($i = 0; $i < 10; $i++) {
            $this->postJson('/api/v1/auth/login', $payload)->assertStatus(401);
        }

        $this->postJson('/api/v1/auth/login', $payload)
            ->assertStatus(429)
            ->assertJson(['success' => false]);
    }
}
