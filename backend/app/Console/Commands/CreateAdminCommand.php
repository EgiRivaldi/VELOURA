<?php

namespace App\Console\Commands;

use App\Models\User;
use Illuminate\Console\Command;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Validator;

class CreateAdminCommand extends Command
{
    protected $signature = 'veloura:create-admin';

    protected $description = 'Membuat akun Admin Toko resmi VELOURA secara interaktif dan aman';

    public function handle(): int
    {
        $this->info('=== Provisioning Akun Admin Toko VELOURA ===');

        $fullName = trim((string) $this->ask('Nama lengkap Admin Toko'));
        $email = strtolower(trim((string) $this->ask('Email Admin Toko')));
        $phone = trim((string) $this->ask('Nomor telepon (opsional, kosongkan jika tidak ada)', ''));
        $password = (string) $this->secret('Password (minimal 8 karakter)');
        $passwordConfirmation = (string) $this->secret('Konfirmasi password');

        $validator = Validator::make([
            'full_name' => $fullName,
            'email' => $email,
            'phone_number' => $phone !== '' ? $phone : null,
            'password' => $password,
            'password_confirmation' => $passwordConfirmation,
        ], [
            'full_name' => 'required|string|min:3|max:100',
            'email' => 'required|string|email|max:100|unique:users,email',
            'phone_number' => 'nullable|string|max:20|unique:users,phone_number',
            'password' => 'required|string|min:8|confirmed',
        ]);

        if ($validator->fails()) {
            foreach ($validator->errors()->all() as $error) {
                $this->error(" - {$error}");
            }
            return self::FAILURE;
        }

        if (!$this->confirm("Buat akun Admin Toko untuk '{$fullName}' ({$email})?", false)) {
            $this->warn('Pembuatan akun Admin Toko dibatalkan.');
            return self::SUCCESS;
        }

        $user = User::create([
            'full_name' => $fullName,
            'email' => $email,
            'phone_number' => $phone !== '' ? $phone : null,
            'password' => Hash::make($password),
            'role' => 'admin',
            'is_active' => true,
            'email_verified_at' => now(),
            'auth_provider' => 'manual',
            'created_at' => now(),
        ]);

        $this->info("Akun Admin Toko berhasil dibuat (ID: {$user->id_user}, Email: {$user->email}, Role: {$user->role}).");

        return self::SUCCESS;
    }
}
