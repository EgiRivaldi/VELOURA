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

    public function test_duplicate_email_and_weak_password_registration_are_rejected(): void
    {
        User::create([
            'full_name' => 'Existing User',
            'email' => 'duplicate@veloura.test',
            'password' => Hash::make('ValidPass123!'),
            'role' => 'customer',
            'is_active' => true,
            'auth_provider' => 'manual',
            'created_at' => now(),
        ]);

        $this->postJson('/api/v1/auth/register', [
            'full_name' => 'Duplicate Attempt',
            'email' => 'DUPLICATE@veloura.test',
            'password' => 'ValidPass123!',
            'password_confirmation' => 'ValidPass123!',
        ])->assertStatus(422)
            ->assertJsonValidationErrors(['email']);

        $this->postJson('/api/v1/auth/register', [
            'full_name' => 'Weak Pass',
            'email' => 'weakpass@veloura.test',
            'password' => '1234',
            'password_confirmation' => 'different',
        ])->assertStatus(422)
            ->assertJsonValidationErrors(['password']);
    }

    public function test_inactive_account_is_blocked_on_login_and_protected_routes(): void
    {
        $inactive = User::create([
            'full_name' => 'Disabled User',
            'email' => 'inactive@veloura.test',
            'password' => Hash::make('ValidPass123!'),
            'role' => 'customer',
            'is_active' => false,
            'auth_provider' => 'manual',
            'created_at' => now(),
        ]);

        $this->postJson('/api/v1/auth/login', [
            'email' => 'inactive@veloura.test',
            'password' => 'ValidPass123!',
        ])->assertStatus(403)
            ->assertJson(['success' => false, 'code' => 'account_inactive']);

        $token = $inactive->createToken('pre_deactivation', ['role:customer'])->plainTextToken;
        $this->withToken($token)
            ->getJson('/api/v1/auth/me')
            ->assertStatus(403)
            ->assertJson(['success' => false, 'code' => 'account_inactive']);
    }

    public function test_portal_scoped_login_separates_customer_and_admin_portals(): void
    {
        User::create([
            'full_name' => 'Portal Customer',
            'email' => 'portal.cust@veloura.test',
            'password' => Hash::make('PortalPass123!'),
            'role' => 'customer',
            'is_active' => true,
            'auth_provider' => 'manual',
            'created_at' => now(),
        ]);

        User::create([
            'full_name' => 'Portal Admin',
            'email' => 'portal.admin@veloura.test',
            'password' => Hash::make('PortalPass123!'),
            'role' => 'admin',
            'is_active' => true,
            'auth_provider' => 'manual',
            'created_at' => now(),
        ]);

        // Customer blocked on admin portal
        $this->postJson('/api/v1/auth/login', [
            'email' => 'portal.cust@veloura.test',
            'password' => 'PortalPass123!',
            'portal' => 'admin',
        ])->assertStatus(403)
            ->assertJson(['code' => 'portal_mismatch']);

        // Admin blocked on customer portal
        $this->postJson('/api/v1/auth/login', [
            'email' => 'portal.admin@veloura.test',
            'password' => 'PortalPass123!',
            'portal' => 'customer',
        ])->assertStatus(403)
            ->assertJson(['code' => 'portal_mismatch']);

        // Admin succeeds on admin portal
        $this->postJson('/api/v1/auth/login', [
            'email' => 'portal.admin@veloura.test',
            'password' => 'PortalPass123!',
            'portal' => 'admin',
        ])->assertOk()
            ->assertJsonPath('data.user.role', 'admin');
    }

    public function test_spa_stateful_session_login_me_and_logout_invalidates_session(): void
    {
        User::create([
            'full_name' => 'SPA Cookie Customer',
            'email' => 'spa.cookie@veloura.test',
            'password' => Hash::make('SpaPass123!'),
            'role' => 'customer',
            'is_active' => true,
            'auth_provider' => 'manual',
            'created_at' => now(),
        ]);

        $headers = [
            'Origin' => 'http://localhost:8080',
            'Referer' => 'http://localhost:8080/',
        ];

        $this->withHeaders($headers)->get('/sanctum/csrf-cookie')->assertNoContent();

        $login = $this->withHeaders($headers)->postJson('/api/v1/auth/login', [
            'email' => 'spa.cookie@veloura.test',
            'password' => 'SpaPass123!',
            'portal' => 'customer',
        ]);

        $login->assertOk()
            ->assertJsonPath('data.session_mode', 'cookie');
        $this->assertArrayNotHasKey('token', $login->json('data'));

        $this->withHeaders($headers)
            ->getJson('/api/v1/auth/me')
            ->assertOk()
            ->assertJsonPath('data.user.email', 'spa.cookie@veloura.test');

        $this->withHeaders($headers)
            ->postJson('/api/v1/auth/logout')
            ->assertOk();

        app('auth')->forgetGuards();

        $this->withHeaders($headers)
            ->getJson('/api/v1/auth/me')
            ->assertStatus(401);
    }
}
