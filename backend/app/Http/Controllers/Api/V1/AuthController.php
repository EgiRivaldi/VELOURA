<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\User;
use App\Services\Auth\FirebaseTokenVerifier;
use App\Services\Auth\FirebaseVerificationException;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Password;
use Illuminate\Support\Facades\Validator;
use Illuminate\Support\Str;
use Illuminate\Validation\Rule;
use Laravel\Sanctum\Http\Middleware\EnsureFrontendRequestsAreStateful;
use Laravel\Sanctum\PersonalAccessToken;

class AuthController extends Controller
{
    public function __construct(
        private readonly FirebaseTokenVerifier $firebaseVerifier
    ) {
    }

    /**
     * Registrasi Akun Customer Baru (role dipaksa 'customer' di server)
     */
    public function register(Request $request): JsonResponse
    {
        $normalizedInput = $request->all();
        if (isset($normalizedInput['email']) && is_string($normalizedInput['email'])) {
            $normalizedInput['email'] = strtolower(trim($normalizedInput['email']));
        }
        if (isset($normalizedInput['phone_number']) && is_string($normalizedInput['phone_number'])) {
            $phone = trim($normalizedInput['phone_number']);
            $normalizedInput['phone_number'] = $phone === '' ? null : $phone;
        }
        if (isset($normalizedInput['username']) && is_string($normalizedInput['username'])) {
            $username = trim($normalizedInput['username']);
            $normalizedInput['username'] = $username === '' ? null : $username;
        }

        $validator = Validator::make($normalizedInput, [
            'full_name' => 'required|string|min:3|max:100',
            'email' => 'required|string|email|max:100|unique:users,email',
            'password' => 'required|string|min:8|confirmed',
            'phone_number' => 'nullable|string|max:20|unique:users,phone_number',
            'username' => 'nullable|string|max:50|unique:users,username',
        ], [
            'full_name.required' => 'Nama lengkap wajib diisi.',
            'full_name.min' => 'Nama lengkap minimal 3 karakter.',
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

        // Keamanan: role selalu dipaksa 'customer' pada registrasi publik
        $user = User::create([
            'full_name' => trim((string) $normalizedInput['full_name']),
            'username' => $normalizedInput['username'] ?? null,
            'email' => $normalizedInput['email'],
            'phone_number' => $normalizedInput['phone_number'] ?? null,
            'password' => Hash::make((string) $request->input('password')),
            'role' => 'customer',
            'is_active' => true,
            'auth_provider' => 'manual',
            'created_at' => now(),
        ]);

        $sessionPayload = $this->establishSession($request, $user);

        return response()->json([
            'success' => true,
            'message' => 'Pendaftaran akun berhasil.',
            'data' => array_merge(
                ['user' => $this->formatUser($user)],
                $sessionPayload
            ),
        ], 201);
    }

    /**
     * Login Email/Username & Password (mendukung pemisahan portal customer vs admin)
     */
    public function login(Request $request): JsonResponse
    {
        $validator = Validator::make($request->all(), [
            'email' => 'required|string|max:100',
            'password' => 'required|string',
            'portal' => 'nullable|string|in:customer,admin',
        ], [
            'email.required' => 'Email atau username wajib diisi.',
            'password.required' => 'Kata sandi wajib diisi.',
            'portal.in' => 'Portal login tidak valid.',
        ]);

        if ($validator->fails()) {
            return response()->json([
                'success' => false,
                'message' => 'Validasi gagal.',
                'errors' => $validator->errors(),
            ], 422);
        }

        $identifier = trim((string) $request->input('email'));
        $password = (string) $request->input('password');
        $portal = $request->input('portal');

        $user = User::where('email', strtolower($identifier))
            ->orWhere('username', $identifier)
            ->first();

        // Pesan generik agar tidak membocorkan keberadaan akun
        if (!$user || empty($user->password) || !Hash::check($password, $user->password)) {
            return response()->json([
                'success' => false,
                'message' => 'Email atau kata sandi tidak valid.',
            ], 401);
        }

        if (!$user->is_active) {
            return response()->json([
                'success' => false,
                'code' => 'account_inactive',
                'message' => 'Akun Anda sedang nonaktif. Hubungi administrator VELOURA.',
            ], 403);
        }

        if ($portal === 'customer' && !$user->isCustomer()) {
            return response()->json([
                'success' => false,
                'code' => 'portal_mismatch',
                'message' => 'Akun pengelola harus masuk melalui halaman Masuk Admin.',
            ], 403);
        }

        if ($portal === 'admin' && !$user->hasRole(['admin', 'super_admin'])) {
            return response()->json([
                'success' => false,
                'code' => 'portal_mismatch',
                'message' => 'Akun ini adalah akun Pelanggan. Gunakan halaman login utama.',
            ], 403);
        }

        $sessionPayload = $this->establishSession($request, $user);

        return response()->json([
            'success' => true,
            'message' => 'Login berhasil.',
            'data' => array_merge(
                ['user' => $this->formatUser($user)],
                $sessionPayload
            ),
        ]);
    }

    /**
     * Autentikasi Google melalui verifikasi kriptografis Firebase ID Token
     */
    public function firebaseLogin(Request $request): JsonResponse
    {
        $validator = Validator::make($request->all(), [
            'id_token' => 'required|string|min:20',
        ], [
            'id_token.required' => 'Token autentikasi Google wajib disertakan.',
        ]);

        if ($validator->fails()) {
            return response()->json([
                'success' => false,
                'message' => 'Permintaan autentikasi Google tidak valid.',
                'errors' => $validator->errors(),
            ], 422);
        }

        try {
            $verified = $this->firebaseVerifier->verify((string) $request->input('id_token'));
        } catch (FirebaseVerificationException $e) {
            return response()->json([
                'success' => false,
                'code' => $e->errorCode,
                'message' => $e->getMessage(),
            ], $e->httpStatus);
        }

        // 1. Cari identitas berdasarkan Firebase UID yang sudah terverifikasi kriptografis
        $user = User::where('provider_uid', $verified->uid)->first();

        if ($user) {
            if (!$user->is_active) {
                return response()->json([
                    'success' => false,
                    'code' => 'account_inactive',
                    'message' => 'Akun Anda sedang nonaktif. Hubungi administrator VELOURA.',
                ], 403);
            }

            if (!$user->isCustomer()) {
                return response()->json([
                    'success' => false,
                    'code' => 'admin_google_forbidden',
                    'message' => 'Akun pengelola tidak dapat menggunakan Google Login.',
                ], 403);
            }

            $updates = [];
            if ($verified->picture && empty($user->profile_photo)) {
                $updates['profile_photo'] = $verified->picture;
            }
            if ($user->email_verified_at === null) {
                $updates['email_verified_at'] = now();
            }
            if (!empty($updates)) {
                $user->update($updates);
            }

            $sessionPayload = $this->establishSession($request, $user);

            return response()->json([
                'success' => true,
                'message' => 'Login dengan Google berhasil.',
                'data' => array_merge(
                    [
                        'user' => $this->formatUser($user->fresh()),
                        'is_new_user' => false,
                    ],
                    $sessionPayload
                ),
            ]);
        }

        // 2. Cek apakah email sudah dimiliki akun lokal existing (JANGAN auto-merge tanpa bukti kepemilikan)
        $existingByEmail = User::where('email', $verified->email)->first();

        if ($existingByEmail) {
            if (!$existingByEmail->isCustomer()) {
                return response()->json([
                    'success' => false,
                    'code' => 'admin_google_forbidden',
                    'message' => 'Email ini terdaftar sebagai akun pengelola dan tidak dapat menggunakan Google Login.',
                ], 403);
            }

            if (!$existingByEmail->is_active) {
                return response()->json([
                    'success' => false,
                    'code' => 'account_inactive',
                    'message' => 'Akun Anda sedang nonaktif. Hubungi administrator VELOURA.',
                ], 403);
            }

            return response()->json([
                'success' => false,
                'code' => 'account_linking_required',
                'message' => 'Email ini sudah terdaftar dengan akun lokal. Masukkan password akun VELOURA Anda untuk menautkan akun Google secara aman.',
                'data' => [
                    'email' => $verified->email,
                ],
            ], 409);
        }

        // 3. Buat akun Customer baru (role selalu customer)
        $newUser = User::create([
            'full_name' => $verified->name,
            'email' => $verified->email,
            'email_verified_at' => now(),
            'password' => null,
            'role' => 'customer',
            'is_active' => true,
            'profile_photo' => $verified->picture,
            'auth_provider' => 'google',
            'provider_uid' => $verified->uid,
            'created_at' => now(),
        ]);

        $sessionPayload = $this->establishSession($request, $newUser);

        return response()->json([
            'success' => true,
            'message' => 'Pendaftaran akun dengan Google berhasil.',
            'data' => array_merge(
                [
                    'user' => $this->formatUser($newUser),
                    'is_new_user' => true,
                ],
                $sessionPayload
            ),
        ], 201);
    }

    /**
     * Penautan Eksplisit Akun Google ke Akun Customer Lokal dengan Bukti Password
     */
    public function linkFirebaseAccount(Request $request): JsonResponse
    {
        $validator = Validator::make($request->all(), [
            'id_token' => 'required|string|min:20',
            'password' => 'required|string',
        ], [
            'id_token.required' => 'Token autentikasi Google wajib disertakan.',
            'password.required' => 'Kata sandi akun lokal wajib diisi untuk verifikasi kepemilikan.',
        ]);

        if ($validator->fails()) {
            return response()->json([
                'success' => false,
                'message' => 'Validasi penautan akun gagal.',
                'errors' => $validator->errors(),
            ], 422);
        }

        try {
            $verified = $this->firebaseVerifier->verify((string) $request->input('id_token'));
        } catch (FirebaseVerificationException $e) {
            return response()->json([
                'success' => false,
                'code' => $e->errorCode,
                'message' => $e->getMessage(),
            ], $e->httpStatus);
        }

        if (User::where('provider_uid', $verified->uid)->exists()) {
            return response()->json([
                'success' => false,
                'code' => 'firebase_uid_already_linked',
                'message' => 'Akun Google ini sudah terhubung dengan akun VELOURA lain.',
            ], 409);
        }

        $user = User::where('email', $verified->email)->first();

        if (!$user || !$user->isCustomer()) {
            return response()->json([
                'success' => false,
                'code' => 'account_link_forbidden',
                'message' => 'Akun ini tidak memenuhi syarat untuk penautan Google.',
            ], 403);
        }

        if (!$user->is_active) {
            return response()->json([
                'success' => false,
                'code' => 'account_inactive',
                'message' => 'Akun Anda sedang nonaktif. Hubungi administrator VELOURA.',
            ], 403);
        }

        if (empty($user->password) || !Hash::check((string) $request->input('password'), $user->password)) {
            return response()->json([
                'success' => false,
                'code' => 'invalid_credentials',
                'message' => 'Kata sandi akun lokal tidak valid. Penautan akun dibatalkan.',
            ], 401);
        }

        $user->update([
            'provider_uid' => $verified->uid,
            'email_verified_at' => $user->email_verified_at ?? now(),
            'profile_photo' => $user->profile_photo ?: $verified->picture,
        ]);

        $sessionPayload = $this->establishSession($request, $user);

        return response()->json([
            'success' => true,
            'message' => 'Akun Google berhasil ditautkan ke akun VELOURA Anda.',
            'data' => array_merge(
                ['user' => $this->formatUser($user->fresh())],
                $sessionPayload
            ),
        ]);
    }

    /**
     * Dapatkan Profil Pengguna yang Sedang Login (Sumber Kebenaran Sesi)
     */
    public function me(Request $request): JsonResponse
    {
        /** @var User $user */
        $user = $request->user();

        return response()->json([
            'success' => true,
            'message' => 'Data profil berhasil diambil.',
            'data' => [
                'user' => $this->formatUser($user),
            ],
        ]);
    }

    /**
     * Perbarui Profil Dasar Pengguna (email dan role tidak dapat diubah)
     */
    public function updateProfile(Request $request): JsonResponse
    {
        /** @var User $user */
        $user = $request->user();

        $normalizedInput = $request->only(['full_name', 'phone_number', 'profile_photo']);
        if (isset($normalizedInput['phone_number']) && is_string($normalizedInput['phone_number'])) {
            $phone = trim($normalizedInput['phone_number']);
            $normalizedInput['phone_number'] = $phone === '' ? null : $phone;
        }

        $validator = Validator::make($normalizedInput, [
            'full_name' => 'required|string|min:2|max:100',
            'phone_number' => [
                'nullable',
                'string',
                'max:20',
                Rule::unique('users', 'phone_number')->ignore($user->id_user, 'id_user'),
            ],
            'profile_photo' => 'nullable|string|max:200000',
        ], [
            'full_name.required' => 'Nama lengkap tidak boleh kosong.',
            'phone_number.unique' => 'Nomor telepon sudah digunakan oleh akun lain.',
        ]);

        if ($validator->fails()) {
            return response()->json([
                'success' => false,
                'message' => 'Validasi profil gagal.',
                'errors' => $validator->errors(),
            ], 422);
        }

        $user->update([
            'full_name' => trim((string) $normalizedInput['full_name']),
            'phone_number' => $normalizedInput['phone_number'] ?? null,
            'profile_photo' => array_key_exists('profile_photo', $normalizedInput)
                ? $normalizedInput['profile_photo']
                : $user->profile_photo,
        ]);

        return response()->json([
            'success' => true,
            'message' => 'Profil berhasil diperbarui.',
            'data' => [
                'user' => $this->formatUser($user->fresh()),
            ],
        ]);
    }

    /**
     * Ganti Password Pengguna Terautentikasi (menegakkan & menyelesaikan must_change_password).
     */
    public function changePassword(Request $request): JsonResponse
    {
        /** @var User $user */
        $user = $request->user();

        $validator = Validator::make($request->all(), [
            'current_password' => 'required|string',
            'password' => ['required', 'string', 'confirmed', \Illuminate\Validation\Rules\Password::min(8)->letters()->numbers()],
        ], [
            'current_password.required' => 'Password saat ini wajib diisi.',
            'password.confirmed' => 'Konfirmasi password baru tidak cocok.',
        ]);

        if ($validator->fails()) {
            return response()->json([
                'success' => false,
                'message' => 'Validasi penggantian password gagal.',
                'errors' => $validator->errors(),
            ], 422);
        }

        if (empty($user->password) || !Hash::check((string) $request->input('current_password'), (string) $user->password)) {
            return response()->json([
                'success' => false,
                'code' => 'invalid_current_password',
                'message' => 'Password saat ini tidak sesuai.',
            ], 422);
        }

        $newPassword = (string) $request->input('password');
        if (Hash::check($newPassword, (string) $user->password)) {
            return response()->json([
                'success' => false,
                'code' => 'password_reuse_forbidden',
                'message' => 'Password baru harus berbeda dari password sementara/saat ini.',
            ], 422);
        }

        $user->update([
            'password' => Hash::make($newPassword),
            'must_change_password' => false,
        ]);

        if ($request->hasSession()) {
            $request->session()->regenerate();
        }

        return response()->json([
            'success' => true,
            'message' => 'Password berhasil diperbarui.',
            'data' => [
                'user' => $this->formatUser($user->fresh()),
            ],
        ]);
    }

    /**
     * Logout & Cabut Sesi (Cookie SPA dan/atau Token Sanctum)
     */
    public function logout(Request $request): JsonResponse
    {
        $user = $request->user();
        $currentToken = $user?->currentAccessToken();

        if ($currentToken instanceof PersonalAccessToken) {
            $currentToken->delete();
        }

        if ($request->hasSession()) {
            Auth::guard('web')->logout();
            $request->session()->invalidate();
            $request->session()->regenerateToken();
        }

        return response()->json([
            'success' => true,
            'message' => 'Logout berhasil. Sesi autentikasi telah diakhiri.',
        ]);
    }

    /**
     * Permintaan Reset Password menggunakan Laravel Password Broker
     */
    public function forgotPassword(Request $request): JsonResponse
    {
        $validator = Validator::make($request->all(), [
            'email' => 'required|string|email|max:100',
        ], [
            'email.required' => 'Alamat email wajib diisi.',
            'email.email' => 'Format alamat email tidak valid.',
        ]);

        if ($validator->fails()) {
            return response()->json([
                'success' => false,
                'message' => 'Validasi gagal.',
                'errors' => $validator->errors(),
            ], 422);
        }

        $email = strtolower(trim((string) $request->input('email')));
        $user = User::where('email', $email)->first();

        if ($user && $user->auth_provider === 'google' && empty($user->password)) {
            return response()->json([
                'success' => false,
                'code' => 'google_account_recovery',
                'message' => 'Akun ini terdaftar menggunakan Google tanpa password lokal. Gunakan pemulihan akun Google di accounts.google.com.',
            ], 422);
        }

        $mailConfigured = $this->isRealSmtpConfigured();

        if ($user && $user->is_active) {
            Password::broker()->sendResetLink(['email' => $email]);
        }

        return response()->json([
            'success' => true,
            'mail_configured' => $mailConfigured,
            'message' => $mailConfigured
                ? 'Jika email terdaftar dan aktif, instruksi reset password telah dikirim.'
                : 'Token reset password telah diproses di server, namun layanan SMTP email belum dikonfigurasi untuk pengiriman email nyata.',
        ]);
    }

    /**
     * Eksekusi Reset Password dengan Token Sekali Pakai Terbatas Waktu
     */
    public function resetPassword(Request $request): JsonResponse
    {
        $validator = Validator::make($request->all(), [
            'token' => 'required|string',
            'email' => 'required|string|email|max:100',
            'password' => 'required|string|min:8|confirmed',
        ], [
            'token.required' => 'Token reset wajib diisi.',
            'email.required' => 'Alamat email wajib diisi.',
            'password.required' => 'Kata sandi baru wajib diisi.',
            'password.min' => 'Kata sandi minimal 8 karakter.',
            'password.confirmed' => 'Konfirmasi kata sandi tidak cocok.',
        ]);

        if ($validator->fails()) {
            return response()->json([
                'success' => false,
                'message' => 'Validasi reset password gagal.',
                'errors' => $validator->errors(),
            ], 422);
        }

        $credentials = [
            'email' => strtolower(trim((string) $request->input('email'))),
            'token' => (string) $request->input('token'),
            'password' => (string) $request->input('password'),
            'password_confirmation' => (string) $request->input('password_confirmation'),
        ];

        $status = Password::broker()->reset($credentials, function (User $user, string $password) {
            $user->forceFill([
                'password' => Hash::make($password),
                'remember_token' => Str::random(60),
            ])->save();

            // Cabut seluruh token lama setelah password diubah
            $user->tokens()->delete();
        });

        if ($status !== Password::PASSWORD_RESET) {
            return response()->json([
                'success' => false,
                'code' => 'invalid_reset_token',
                'message' => 'Token reset password tidak valid atau sudah kedaluwarsa.',
            ], 422);
        }

        return response()->json([
            'success' => true,
            'message' => 'Kata sandi berhasil diperbarui. Silakan masuk dengan kata sandi baru.',
        ]);
    }

    /**
     * Membentuk sesi SPA stateful (HttpOnly cookie + regenerate) atau token Sanctum untuk klien stateless.
     *
     * @return array<string, mixed>
     */
    private function establishSession(Request $request, User $user): array
    {
        if (EnsureFrontendRequestsAreStateful::fromFrontend($request) && $request->hasSession()) {
            Auth::guard('web')->login($user);
            $request->session()->regenerate();

            return [
                'session_mode' => 'cookie',
            ];
        }

        $expirationMinutes = (int) config('sanctum.expiration', 1440);
        $expiresAt = $expirationMinutes > 0 ? now()->addMinutes($expirationMinutes) : null;
        $token = $user->createToken('auth_token', ["role:{$user->role}"], $expiresAt)->plainTextToken;

        return [
            'session_mode' => 'token',
            'token' => $token,
        ];
    }

    /**
     * @return array<string, mixed>
     */
    private function formatUser(User $user): array
    {
        return [
            'id_user' => $user->id_user,
            'full_name' => $user->full_name,
            'username' => $user->username,
            'email' => $user->email,
            'role' => $user->role,
            'phone_number' => $user->phone_number,
            'profile_photo' => $user->profile_photo,
            'auth_provider' => $user->auth_provider,
            'firebase_uid' => $user->provider_uid,
            'is_active' => (bool) $user->is_active,
            'must_change_password' => (bool) ($user->must_change_password ?? false),
            'email_verified' => $user->email_verified_at !== null,
            'has_password' => !empty($user->password),
            'created_at' => $user->created_at?->toIso8601String(),
        ];
    }

    private function isRealSmtpConfigured(): bool
    {
        $mailer = (string) config('mail.default', 'log');
        if (in_array($mailer, ['log', 'array'], true)) {
            return false;
        }

        if ($mailer === 'smtp') {
            $host = (string) config('mail.mailers.smtp.host', '');
            return $host !== '' && !in_array($host, ['mailhog', '127.0.0.1', 'localhost'], true);
        }

        return true;
    }
}
