<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\User;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Validator;

class AuthController extends Controller
{
    /**
     * Registrasi Akun Customer Baru
     */
    public function register(Request $request): JsonResponse
    {
        $normalizedInput = $request->all();
        if (isset($normalizedInput['email']) && is_string($normalizedInput['email'])) {
            $normalizedInput['email'] = strtolower(trim($normalizedInput['email']));
        }

        $validator = Validator::make($normalizedInput, [
            'full_name' => 'required|string|max:100',
            'email' => 'required|string|email|max:100|unique:users,email',
            'password' => 'required|string|min:8|confirmed',
            'phone_number' => 'nullable|string|max:20|unique:users,phone_number',
            'username' => 'nullable|string|max:50|unique:users,username',
        ], [
            'full_name.required' => 'Nama lengkap wajib diisi.',
            'email.required' => 'Alamat email wajib diisi.',
            'email.email' => 'Format alamat email tidak valid.',
            'email.unique' => 'Alamat email sudah terdaftar.',
            'password.required' => 'Kata sandi wajib diisi.',
            'password.min' => 'Kata sandi minimal 8 karakter.',
            'password.confirmed' => 'Konfirmasi kata sandi tidak cocok.',
            'phone_number.unique' => 'Nomor telepon sudah terdaftar.',
            'username.unique' => 'Username sudah digunakan.',
        ]);

        if ($validator->fails()) {
            return response()->json([
                'success' => false,
                'message' => 'Validasi gagal.',
                'errors' => $validator->errors(),
            ], 422);
        }

        // Keamanan: Role dipaksa 'customer' terlepas dari input pengguna
        $user = User::create([
            'full_name' => $request->input('full_name'),
            'username' => $request->input('username') ?: null,
            'email' => strtolower(trim($request->input('email'))),
            'phone_number' => $request->input('phone_number') ?: null,
            'password' => Hash::make($request->input('password')),
            'role' => 'customer',
            'auth_provider' => 'manual',
            'created_at' => now(),
        ]);

        $token = $user->createToken('auth_token', ['role:customer'])->plainTextToken;

        return response()->json([
            'success' => true,
            'message' => 'Pendaftaran akun berhasil.',
            'data' => [
                'user' => [
                    'id_user' => $user->id_user,
                    'full_name' => $user->full_name,
                    'email' => $user->email,
                    'role' => $user->role,
                    'phone_number' => $user->phone_number,
                    'profile_photo' => $user->profile_photo,
                ],
                'token' => $token,
            ],
        ], 201);
    }

    /**
     * Login Akun
     */
    public function login(Request $request): JsonResponse
    {
        $normalizedInput = $request->all();
        if (isset($normalizedInput['email']) && is_string($normalizedInput['email'])) {
            $normalizedInput['email'] = strtolower(trim($normalizedInput['email']));
        }

        $validator = Validator::make($normalizedInput, [
            'email' => 'required|string',
            'password' => 'required|string',
        ], [
            'email.required' => 'Email atau username wajib diisi.',
            'password.required' => 'Kata sandi wajib diisi.',
        ]);

        if ($validator->fails()) {
            return response()->json([
                'success' => false,
                'message' => 'Validasi gagal.',
                'errors' => $validator->errors(),
            ], 422);
        }

        $identifier = trim($request->input('email'));
        $password = $request->input('password');

        $user = User::where('email', strtolower($identifier))
            ->orWhere('username', $identifier)
            ->first();

        if (!$user || empty($user->password) || !Hash::check($password, $user->password)) {
            return response()->json([
                'success' => false,
                'message' => 'Kredensial tidak valid. Email/username atau kata sandi salah.',
            ], 401);
        }

        $token = $user->createToken('auth_token', ["role:{$user->role}"])->plainTextToken;

        return response()->json([
            'success' => true,
            'message' => 'Login berhasil.',
            'data' => [
                'user' => [
                    'id_user' => $user->id_user,
                    'full_name' => $user->full_name,
                    'email' => $user->email,
                    'role' => $user->role,
                    'phone_number' => $user->phone_number,
                    'profile_photo' => $user->profile_photo,
                ],
                'token' => $token,
            ],
        ]);
    }

    /**
     * Dapatkan Profil Pengguna yang Sedang Login
     */
    public function me(Request $request): JsonResponse
    {
        $user = $request->user();

        return response()->json([
            'success' => true,
            'message' => 'Data profil berhasil diambil.',
            'data' => [
                'user' => [
                    'id_user' => $user->id_user,
                    'full_name' => $user->full_name,
                    'username' => $user->username,
                    'email' => $user->email,
                    'role' => $user->role,
                    'phone_number' => $user->phone_number,
                    'profile_photo' => $user->profile_photo,
                    'created_at' => $user->created_at?->toIso8601String(),
                ],
            ],
        ]);
    }

    /**
     * Logout & Cabut Token Akses
     */
    public function logout(Request $request): JsonResponse
    {
        $request->user()->currentAccessToken()?->delete();

        return response()->json([
            'success' => true,
            'message' => 'Logout berhasil. Sesi token telah dicabut.',
        ]);
    }
}

