<?php

namespace Tests\Feature;

use App\Models\User;
use Illuminate\Foundation\Testing\DatabaseTransactions;
use Illuminate\Support\Facades\Hash;
use Tests\TestCase;

class Phase8FinalSecurityHardeningTest extends TestCase
{
    use DatabaseTransactions;

    public function test_must_change_password_is_enforced_by_backend_and_blocks_password_reuse(): void
    {
        $admin = User::create([
            'full_name' => 'Temp Admin P8',
            'email' => 'temp.p8.' . uniqid() . '@veloura.test',
            'password' => Hash::make('TempPass123'),
            'role' => 'admin',
            'is_active' => true,
            'must_change_password' => true,
            'created_at' => now(),
        ]);

        // Akses /auth/me tetap diizinkan agar frontend tahu must_change_password = true
        $this->actingAs($admin, 'sanctum')
            ->getJson('/api/v1/auth/me')
            ->assertOk()
            ->assertJsonPath('data.user.must_change_password', true);

        // Akses operasional Admin diblokir 403 sampai password sementara diganti
        $this->actingAs($admin, 'sanctum')
            ->getJson('/api/v1/admin/dashboard')
            ->assertStatus(403)
            ->assertJsonPath('code', 'password_change_required');

        // Mengulang password sementara yang sama ditolak 422
        $this->actingAs($admin, 'sanctum')
            ->postJson('/api/v1/auth/change-password', [
                'current_password' => 'TempPass123',
                'password' => 'TempPass123',
                'password_confirmation' => 'TempPass123',
            ])
            ->assertStatus(422)
            ->assertJsonPath('code', 'password_reuse_forbidden');

        // Mengganti ke password baru yang kuat berhasil dan membuka akses operasional
        $this->actingAs($admin, 'sanctum')
            ->postJson('/api/v1/auth/change-password', [
                'current_password' => 'TempPass123',
                'password' => 'StrongPass789',
                'password_confirmation' => 'StrongPass789',
            ])
            ->assertOk()
            ->assertJsonPath('data.user.must_change_password', false);

        $this->actingAs($admin->fresh(), 'sanctum')
            ->getJson('/api/v1/admin/dashboard')
            ->assertOk();
    }

    public function test_forgot_password_does_not_enumerate_accounts_and_reports_smtp_honestly(): void
    {
        config()->set('mail.default', 'log');

        $respExisting = $this->postJson('/api/v1/auth/forgot-password', [
            'email' => 'nonexistent.' . uniqid() . '@veloura.test',
        ]);

        $respExisting->assertOk();
        // Tidak pernah mengklaim email terkirim bila SMTP belum dikonfigurasi
        $this->assertFalse((bool) ($respExisting->json('data.email_sent') ?? false));
    }
}
