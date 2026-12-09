<?php

namespace Tests\Feature;

use App\Models\User;
use App\Services\Auth\FirebaseTokenVerifier;
use App\Services\Auth\GooglePublicKeyFirebaseVerifier;
use Firebase\JWT\JWT;
use Illuminate\Foundation\Testing\DatabaseTransactions;
use Illuminate\Http\Client\ConnectionException;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Notification;
use Illuminate\Support\Facades\Password;
use Tests\TestCase;

class FirebaseAuthAndRecoveryTest extends TestCase
{
    use DatabaseTransactions;

    private static ?string $cachedPrivateKeyPem = null;
    private static ?string $cachedPublicKeyPem = null;
    private static ?string $cachedAttackerPrivateKeyPem = null;
    private string $kid = 'test-rsa-key-1';

    private static function generateRsaKeyPair(): array
    {
        $options = [
            'private_key_bits' => 2048,
            'private_key_type' => OPENSSL_KEYTYPE_RSA,
        ];

        $candidateConfigs = [
            dirname(PHP_BINARY) . DIRECTORY_SEPARATOR . 'extras' . DIRECTORY_SEPARATOR . 'ssl' . DIRECTORY_SEPARATOR . 'openssl.cnf',
            'C:\\tools\\php84\\extras\\ssl\\openssl.cnf',
            'C:\\xampp\\apache\\conf\\openssl.cnf',
            'C:\\xampp\\php\\extras\\openssl\\openssl.cnf',
        ];

        foreach ($candidateConfigs as $cfg) {
            if (is_file($cfg)) {
                $options['config'] = $cfg;
                break;
            }
        }

        $resource = openssl_pkey_new($options);
        if ($resource === false) {
            throw new \RuntimeException('Failed to generate RSA-2048 test key: ' . (openssl_error_string() ?: 'unknown'));
        }

        openssl_pkey_export($resource, $privatePem, null, $options);
        $details = openssl_pkey_get_details($resource);

        return [$privatePem, $details['key']];
    }

    protected function setUp(): void
    {
        parent::setUp();

        if (self::$cachedPrivateKeyPem === null) {
            [self::$cachedPrivateKeyPem, self::$cachedPublicKeyPem] = self::generateRsaKeyPair();
            [self::$cachedAttackerPrivateKeyPem] = self::generateRsaKeyPair();
        }

        // Bind REAL cryptographic verifier with ephemeral in-memory RSA public key (no network call)
        $kid = $this->kid;
        $pubPem = self::$cachedPublicKeyPem;
        $this->app->singleton(FirebaseTokenVerifier::class, function () use ($kid, $pubPem) {
            return new GooglePublicKeyFirebaseVerifier('veloura-13191', fn (bool $refresh) => [$kid => $pubPem]);
        });
    }

    private function signFirebaseToken(array $overrides = [], ?string $privateKey = null, ?string $kid = null): string
    {
        $now = time();
        $payload = array_merge([
            'aud' => 'veloura-13191',
            'iss' => 'https://securetoken.google.com/veloura-13191',
            'sub' => 'fb_uid_valid_001',
            'iat' => $now - 30,
            'auth_time' => $now - 30,
            'exp' => $now + 3600,
            'email' => 'nadia.google@veloura.test',
            'email_verified' => true,
            'name' => 'Nadia Google Customer',
            'picture' => 'https://lh3.googleusercontent.com/test-avatar',
            'firebase' => [
                'sign_in_provider' => 'google.com',
            ],
        ], $overrides);

        return JWT::encode($payload, $privateKey ?? self::$cachedPrivateKeyPem, 'RS256', $kid ?? $this->kid);
    }

    public function test_valid_firebase_google_token_creates_customer_and_does_not_duplicate_uid(): void
    {
        $token = $this->signFirebaseToken();

        $first = $this->postJson('/api/v1/auth/firebase', ['id_token' => $token]);
        $first->assertStatus(201)
            ->assertJson([
                'success' => true,
                'data' => [
                    'is_new_user' => true,
                    'user' => [
                        'email' => 'nadia.google@veloura.test',
                        'full_name' => 'Nadia Google Customer',
                        'role' => 'customer',
                        'auth_provider' => 'google',
                        'firebase_uid' => 'fb_uid_valid_001',
                        'email_verified' => true,
                    ],
                ],
            ]);

        $firstUserId = $first->json('data.user.id_user');

        // Subsequent login with the same Firebase UID returns the SAME user without duplicating
        $second = $this->postJson('/api/v1/auth/firebase', ['id_token' => $token]);
        $second->assertOk()
            ->assertJson([
                'success' => true,
                'data' => [
                    'is_new_user' => false,
                    'user' => [
                        'id_user' => $firstUserId,
                        'role' => 'customer',
                        'firebase_uid' => 'fb_uid_valid_001',
                    ],
                ],
            ]);

        $this->assertSame(1, User::where('provider_uid', 'fb_uid_valid_001')->count());
    }

    public function test_fake_or_tampered_firebase_token_is_rejected_with_401(): void
    {
        // Completely fake format
        $this->postJson('/api/v1/auth/firebase', [
            'id_token' => 'not.a.valid_jwt_signature_at_all_1234567890',
        ])->assertStatus(401);

        // Signed with a different attacker RSA key
        $forgedToken = $this->signFirebaseToken([], self::$cachedAttackerPrivateKeyPem);

        $this->postJson('/api/v1/auth/firebase', [
            'id_token' => $forgedToken,
        ])->assertStatus(401)
            ->assertJson(['success' => false, 'code' => 'invalid_signature']);
    }

    public function test_expired_firebase_token_is_rejected_with_401(): void
    {
        $expiredToken = $this->signFirebaseToken([
            'iat' => time() - 7200,
            'auth_time' => time() - 7200,
            'exp' => time() - 300,
        ]);

        $this->postJson('/api/v1/auth/firebase', ['id_token' => $expiredToken])
            ->assertStatus(401)
            ->assertJson(['success' => false, 'code' => 'token_expired']);
    }

    public function test_firebase_token_from_another_project_is_rejected_with_401(): void
    {
        $wrongProjectToken = $this->signFirebaseToken([
            'aud' => 'other-firebase-project',
            'iss' => 'https://securetoken.google.com/other-firebase-project',
        ]);

        $this->postJson('/api/v1/auth/firebase', ['id_token' => $wrongProjectToken])
            ->assertStatus(401)
            ->assertJson(['success' => false, 'code' => 'invalid_audience']);
    }

    public function test_non_google_provider_and_unverified_email_tokens_are_rejected(): void
    {
        $nonGoogleToken = $this->signFirebaseToken([
            'firebase' => ['sign_in_provider' => 'facebook.com'],
        ]);

        $this->postJson('/api/v1/auth/firebase', ['id_token' => $nonGoogleToken])
            ->assertStatus(403)
            ->assertJson(['success' => false, 'code' => 'provider_not_allowed']);

        $unverifiedToken = $this->signFirebaseToken([
            'email_verified' => false,
        ]);

        $this->postJson('/api/v1/auth/firebase', ['id_token' => $unverifiedToken])
            ->assertStatus(403)
            ->assertJson(['success' => false, 'code' => 'email_not_verified']);
    }

    public function test_account_linking_conflict_requires_local_password_verification(): void
    {
        $localUser = User::create([
            'full_name' => 'Sari Local Customer',
            'email' => 'sari.conflict@veloura.test',
            'password' => Hash::make('LocalSecret123!'),
            'role' => 'customer',
            'is_active' => true,
            'auth_provider' => 'manual',
            'created_at' => now(),
        ]);

        $token = $this->signFirebaseToken([
            'sub' => 'fb_uid_link_target_01',
            'email' => 'sari.conflict@veloura.test',
            'name' => 'Sari Google',
        ]);

        // Must NOT auto-merge by email alone
        $this->postJson('/api/v1/auth/firebase', ['id_token' => $token])
            ->assertStatus(409)
            ->assertJson([
                'success' => false,
                'code' => 'account_linking_required',
            ]);

        $this->assertNull($localUser->fresh()->provider_uid);

        // Wrong local password fails linking
        $this->postJson('/api/v1/auth/firebase/link', [
            'id_token' => $token,
            'password' => 'WrongPassword!',
        ])->assertStatus(401);

        $this->assertNull($localUser->fresh()->provider_uid);

        // Correct local password links Firebase UID cleanly
        $this->postJson('/api/v1/auth/firebase/link', [
            'id_token' => $token,
            'password' => 'LocalSecret123!',
        ])->assertOk()
            ->assertJson([
                'success' => true,
                'data' => [
                    'user' => [
                        'id_user' => $localUser->id_user,
                        'firebase_uid' => 'fb_uid_link_target_01',
                        'role' => 'customer',
                    ],
                ],
            ]);

        $this->assertSame('fb_uid_link_target_01', $localUser->fresh()->provider_uid);
    }

    public function test_google_login_cannot_take_over_admin_or_super_admin_account(): void
    {
        User::create([
            'full_name' => 'Owner Official',
            'email' => 'owner.official@veloura.test',
            'password' => Hash::make('OwnerSecret123!'),
            'role' => 'super_admin',
            'is_active' => true,
            'auth_provider' => 'manual',
            'created_at' => now(),
        ]);

        $token = $this->signFirebaseToken([
            'sub' => 'fb_uid_admin_takeover',
            'email' => 'owner.official@veloura.test',
        ]);

        $this->postJson('/api/v1/auth/firebase', ['id_token' => $token])
            ->assertStatus(403)
            ->assertJson(['success' => false, 'code' => 'admin_google_forbidden']);

        $this->postJson('/api/v1/auth/firebase/link', [
            'id_token' => $token,
            'password' => 'OwnerSecret123!',
        ])->assertStatus(403);
    }

    public function test_profile_update_isolates_user_identity_and_keeps_role_and_email_immutable(): void
    {
        $user = User::create([
            'full_name' => 'Dina Awal',
            'email' => 'dina.profile@veloura.test',
            'password' => Hash::make('ProfilePass123!'),
            'role' => 'customer',
            'is_active' => true,
            'auth_provider' => 'manual',
            'created_at' => now(),
        ]);

        $token = $user->createToken('test', ['role:customer'])->plainTextToken;

        $this->withToken($token)
            ->putJson('/api/v1/auth/profile', [
                'full_name' => 'Dina Diperbarui',
                'phone_number' => '081233344455',
                'email' => 'hijack@veloura.test',
                'role' => 'super_admin',
            ])
            ->assertOk()
            ->assertJson([
                'success' => true,
                'data' => [
                    'user' => [
                        'id_user' => $user->id_user,
                        'full_name' => 'Dina Diperbarui',
                        'phone_number' => '081233344455',
                        'email' => 'dina.profile@veloura.test',
                        'role' => 'customer',
                    ],
                ],
            ]);

        $fresh = $user->fresh();
        $this->assertSame('dina.profile@veloura.test', $fresh->email);
        $this->assertSame('customer', $fresh->role);
    }

    public function test_forgot_password_and_single_use_reset_token_flow(): void
    {
        Notification::fake();

        $googleUser = User::create([
            'full_name' => 'Google Only',
            'email' => 'google.reset@veloura.test',
            'password' => null,
            'role' => 'customer',
            'is_active' => true,
            'auth_provider' => 'google',
            'provider_uid' => 'fb_uid_google_reset_1',
            'created_at' => now(),
        ]);

        // Google-only user directed to Google recovery
        $this->postJson('/api/v1/auth/forgot-password', [
            'email' => $googleUser->email,
        ])->assertStatus(422)
            ->assertJson(['success' => false, 'code' => 'google_account_recovery']);

        // Manual customer user creates reset token and resets password
        $manualUser = User::create([
            'full_name' => 'Putri Reset',
            'email' => 'putri.reset@veloura.test',
            'password' => Hash::make('OldPassword123!'),
            'role' => 'customer',
            'is_active' => true,
            'auth_provider' => 'manual',
            'created_at' => now(),
        ]);

        $manualUser->createToken('old_session', ['role:customer']);
        $this->assertSame(1, $manualUser->tokens()->count());

        $this->postJson('/api/v1/auth/forgot-password', [
            'email' => $manualUser->email,
        ])->assertOk()
            ->assertJson(['success' => true]);

        $this->assertDatabaseHas('password_reset_tokens', [
            'email' => $manualUser->email,
        ]);

        // Generate a fresh known token via Password broker and verify single-use reset
        $resetToken = Password::broker()->createToken($manualUser);

        $this->postJson('/api/v1/auth/reset-password', [
            'token' => $resetToken,
            'email' => $manualUser->email,
            'password' => 'NewSecurePass456!',
            'password_confirmation' => 'NewSecurePass456!',
        ])->assertOk()
            ->assertJson(['success' => true]);

        $this->assertTrue(Hash::check('NewSecurePass456!', $manualUser->fresh()->password));
        $this->assertSame(0, $manualUser->tokens()->count());

        // Reusing the same token must fail (single-use)
        $this->postJson('/api/v1/auth/reset-password', [
            'token' => $resetToken,
            'email' => $manualUser->email,
            'password' => 'AnotherPass789!',
            'password_confirmation' => 'AnotherPass789!',
        ])->assertStatus(422);

        $this->assertNull(DB::table('password_reset_tokens')->where('email', $manualUser->email)->first());
    }

    public function test_artisan_provisioning_commands_create_official_super_admin_and_admin(): void
    {
        $this->artisan('veloura:create-super-admin')
            ->expectsQuestion('Nama lengkap Super Admin', 'Owner Resmi Test')
            ->expectsQuestion('Email Super Admin', 'owner.cmd@veloura.test')
            ->expectsQuestion('Nomor telepon (opsional, kosongkan jika tidak ada)', '081100099988')
            ->expectsQuestion('Password (minimal 8 karakter)', 'OwnerStrong123!')
            ->expectsQuestion('Konfirmasi password', 'OwnerStrong123!')
            ->expectsConfirmation("Buat akun Super Admin untuk 'Owner Resmi Test' (owner.cmd@veloura.test)?", 'yes')
            ->assertExitCode(0);

        $sa = User::where('email', 'owner.cmd@veloura.test')->first();
        $this->assertNotNull($sa);
        $this->assertSame('super_admin', $sa->role);
        $this->assertTrue($sa->is_active);
        $this->assertTrue(Hash::check('OwnerStrong123!', $sa->password));

        $this->artisan('veloura:create-admin')
            ->expectsQuestion('Nama lengkap Admin Toko', 'Admin Resmi Test')
            ->expectsQuestion('Email Admin Toko', 'admin.cmd@veloura.test')
            ->expectsQuestion('Nomor telepon (opsional, kosongkan jika tidak ada)', '')
            ->expectsQuestion('Password (minimal 8 karakter)', 'AdminStrong123!')
            ->expectsQuestion('Konfirmasi password', 'AdminStrong123!')
            ->expectsConfirmation("Buat akun Admin Toko untuk 'Admin Resmi Test' (admin.cmd@veloura.test)?", 'yes')
            ->assertExitCode(0);

        $admin = User::where('email', 'admin.cmd@veloura.test')->first();
        $this->assertNotNull($admin);
        $this->assertSame('admin', $admin->role);
        $this->assertTrue($admin->is_active);
        $this->assertTrue(Hash::check('AdminStrong123!', $admin->password));
    }

    public function test_firebase_verifier_handles_google_certs_connection_failure_gracefully(): void
    {
        Cache::forget(GooglePublicKeyFirebaseVerifier::CACHE_KEY);
        Http::fake([
            GooglePublicKeyFirebaseVerifier::GOOGLE_CERTS_URL => fn () => throw new ConnectionException('cURL error 60: simulated TLS failure'),
        ]);

        $this->app->singleton(FirebaseTokenVerifier::class, fn () => new GooglePublicKeyFirebaseVerifier('veloura-13191'));

        $token = $this->signFirebaseToken();
        $this->postJson('/api/v1/auth/firebase', ['id_token' => $token])
            ->assertStatus(503)
            ->assertJson([
                'success' => false,
                'code' => 'certs_fetch_failed',
            ]);

        $this->assertNull(Cache::get(GooglePublicKeyFirebaseVerifier::CACHE_KEY));
    }

    public function test_firebase_verifier_rejects_non_200_and_malformed_google_certs_response(): void
    {
        Cache::forget(GooglePublicKeyFirebaseVerifier::CACHE_KEY);
        Http::fake([
            GooglePublicKeyFirebaseVerifier::GOOGLE_CERTS_URL => Http::sequence()
                ->push(['error' => 'upstream down'], 502)
                ->push(['bad-kid' => 'not-a-pem-cert'], 200),
        ]);

        $this->app->singleton(FirebaseTokenVerifier::class, fn () => new GooglePublicKeyFirebaseVerifier('veloura-13191'));
        $token = $this->signFirebaseToken();

        // Non-200 response -> 503 certs_fetch_failed
        $this->postJson('/api/v1/auth/firebase', ['id_token' => $token])
            ->assertStatus(503)
            ->assertJson(['success' => false, 'code' => 'certs_fetch_failed']);

        // Malformed non-PEM cert response -> 503 certs_empty & not cached
        $this->postJson('/api/v1/auth/firebase', ['id_token' => $token])
            ->assertStatus(503)
            ->assertJson(['success' => false, 'code' => 'certs_empty']);

        $this->assertNull(Cache::get(GooglePublicKeyFirebaseVerifier::CACHE_KEY));
    }

    public function test_firebase_verifier_caches_public_keys_and_refreshes_on_key_rotation(): void
    {
        Cache::forget(GooglePublicKeyFirebaseVerifier::CACHE_KEY);
        $rotatedKid = 'rotated-rsa-key-2';
        [$rotatedPrivPem, $rotatedPubPem] = self::generateRsaKeyPair();

        Http::fake([
            GooglePublicKeyFirebaseVerifier::GOOGLE_CERTS_URL => Http::sequence()
                ->push([$this->kid => self::$cachedPublicKeyPem], 200, ['Cache-Control' => 'public, max-age=1800'])
                ->push([
                    $this->kid => self::$cachedPublicKeyPem,
                    $rotatedKid => $rotatedPubPem,
                ], 200, ['Cache-Control' => 'public, max-age=1800']),
        ]);

        $this->app->singleton(FirebaseTokenVerifier::class, fn () => new GooglePublicKeyFirebaseVerifier('veloura-13191'));

        // First call fetches cert set #1 and caches it
        $token1 = $this->signFirebaseToken(['sub' => 'fb_uid_cache_1', 'email' => 'cache1@veloura.test']);
        $this->postJson('/api/v1/auth/firebase', ['id_token' => $token1])->assertStatus(201);

        // Second call with same kid uses cached certs (no second HTTP call)
        $token2 = $this->signFirebaseToken(['sub' => 'fb_uid_cache_2', 'email' => 'cache2@veloura.test']);
        $this->postJson('/api/v1/auth/firebase', ['id_token' => $token2])->assertStatus(201);
        Http::assertSentCount(1);

        // Third call with rotated kid triggers a single controlled refresh and succeeds
        $rotatedToken = $this->signFirebaseToken(
            ['sub' => 'fb_uid_rotated_3', 'email' => 'rotated3@veloura.test'],
            $rotatedPrivPem,
            $rotatedKid
        );
        $this->postJson('/api/v1/auth/firebase', ['id_token' => $rotatedToken])->assertStatus(201);
        Http::assertSentCount(2);
    }

    public function test_firebase_verifier_fails_closed_when_configured_ca_bundle_is_unreadable(): void
    {
        Cache::forget(GooglePublicKeyFirebaseVerifier::CACHE_KEY);
        $this->app->singleton(
            FirebaseTokenVerifier::class,
            fn () => new GooglePublicKeyFirebaseVerifier('veloura-13191', null, 'C:\\nonexistent\\missing_ca.pem')
        );

        $token = $this->signFirebaseToken();
        $this->postJson('/api/v1/auth/firebase', ['id_token' => $token])
            ->assertStatus(500)
            ->assertJson([
                'success' => false,
                'code' => 'certs_ca_bundle_invalid',
            ]);
    }
}
