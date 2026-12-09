<?php

namespace App\Services\Auth;

use Closure;
use Firebase\JWT\BeforeValidException;
use Firebase\JWT\ExpiredException;
use Firebase\JWT\JWT;
use Firebase\JWT\Key;
use Firebase\JWT\SignatureInvalidException;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;
use Throwable;

/**
 * Verifier kriptografis RS256 untuk Firebase ID Token menggunakan sertifikat publik resmi Google.
 *
 * Catatan keamanan:
 * - Memverifikasi signature RS256, alg, kid, aud, iss, exp, iat, auth_time, sub, email_verified,
 *   dan sign_in_provider === 'google.com' sesuai dokumentasi resmi Firebase.
 * - Verifikasi TLS dan hostname selalu aktif (tidak pernah menggunakan verify => false / withoutVerifying).
 * - Pemeriksaan status revocation/disabled di sisi Firebase Admin API memerlukan Firebase Service
 *   Account (tidak tersedia tanpa file kredensial service account) dan didokumentasikan secara eksplisit.
 */
class GooglePublicKeyFirebaseVerifier implements FirebaseTokenVerifier
{
    public const GOOGLE_CERTS_URL = 'https://www.googleapis.com/robot/v1/metadata/x509/securetoken@system.gserviceaccount.com';
    public const CACHE_KEY = 'veloura:firebase_google_x509_certs';
    private const ALLOWED_PROVIDER = 'google.com';
    private const CLOCK_SKEW_LEEWAY_SECONDS = 60;

    private string $projectId;
    private ?string $configuredCaBundle;
    private int $httpTimeout;

    /** @var Closure(bool): array<string, string>|null */
    private ?Closure $certificateLoader;

    /**
     * @param  Closure(bool): array<string, string>|null  $certificateLoader
     */
    public function __construct(
        ?string $projectId = null,
        ?Closure $certificateLoader = null,
        ?string $caBundle = null,
        ?int $httpTimeout = null,
    ) {
        $this->projectId = trim((string) ($projectId ?? config('services.firebase.project_id', '')));
        $rawCa = $caBundle ?? config('services.firebase.ca_bundle');
        $this->configuredCaBundle = is_string($rawCa) && trim($rawCa) !== '' ? trim($rawCa) : null;
        $timeout = (int) ($httpTimeout ?? config('services.firebase.http_timeout', 10));
        $this->httpTimeout = max(3, min(30, $timeout));
        $this->certificateLoader = $certificateLoader;
    }

    public function verify(string $idToken): VerifiedFirebaseToken
    {
        if ($this->projectId === '') {
            throw new FirebaseVerificationException(
                'firebase_misconfigured',
                'Konfigurasi Firebase Project ID belum diatur pada server.',
                500
            );
        }

        $segments = explode('.', trim($idToken));
        if (count($segments) !== 3) {
            throw new FirebaseVerificationException(
                'invalid_token_format',
                'Token autentikasi Google tidak valid.'
            );
        }

        $header = $this->decodeHeader($segments[0]);
        $alg = $header['alg'] ?? null;
        $kid = $header['kid'] ?? null;

        if ($alg !== 'RS256') {
            throw new FirebaseVerificationException(
                'invalid_algorithm',
                'Algoritma tanda tangan token Google tidak didukung.'
            );
        }

        if (!is_string($kid) || trim($kid) === '') {
            throw new FirebaseVerificationException(
                'missing_kid',
                'Identitas kunci penandatanganan token Google tidak ditemukan.'
            );
        }

        $publicCertPem = $this->resolveCertificateForKid($kid);
        if ($publicCertPem === null) {
            throw new FirebaseVerificationException(
                'unknown_signing_key',
                'Kunci publik penandatanganan token Google tidak dikenali.'
            );
        }

        $publicKey = openssl_pkey_get_public($publicCertPem);
        if ($publicKey === false) {
            throw new FirebaseVerificationException(
                'invalid_signing_key',
                'Gagal memuat kunci publik verifikasi Google.',
                503
            );
        }

        try {
            JWT::$leeway = self::CLOCK_SKEW_LEEWAY_SECONDS;
            $decoded = JWT::decode($idToken, new Key($publicKey, 'RS256'));
        } catch (ExpiredException $e) {
            throw new FirebaseVerificationException(
                'token_expired',
                'Sesi token Google sudah kedaluwarsa. Silakan masuk kembali.'
            );
        } catch (BeforeValidException $e) {
            throw new FirebaseVerificationException(
                'token_not_yet_valid',
                'Waktu penerbitan token Google tidak valid.'
            );
        } catch (SignatureInvalidException $e) {
            throw new FirebaseVerificationException(
                'invalid_signature',
                'Tanda tangan kriptografis token Google tidak valid.'
            );
        } catch (Throwable $e) {
            throw new FirebaseVerificationException(
                'invalid_token',
                'Verifikasi token Google gagal.'
            );
        }

        $now = time();
        $expectedIssuer = 'https://securetoken.google.com/' . $this->projectId;

        $aud = $decoded->aud ?? null;
        if (!is_string($aud) || !hash_equals($this->projectId, $aud)) {
            throw new FirebaseVerificationException(
                'invalid_audience',
                'Token Google tidak ditujukan untuk aplikasi VELOURA.'
            );
        }

        $iss = $decoded->iss ?? null;
        if (!is_string($iss) || !hash_equals($expectedIssuer, $iss)) {
            throw new FirebaseVerificationException(
                'invalid_issuer',
                'Penerbit token Google tidak sesuai dengan proyek VELOURA.'
            );
        }

        $exp = isset($decoded->exp) && is_numeric($decoded->exp) ? (int) $decoded->exp : 0;
        if ($exp <= $now) {
            throw new FirebaseVerificationException(
                'token_expired',
                'Sesi token Google sudah kedaluwarsa. Silakan masuk kembali.'
            );
        }

        $iat = isset($decoded->iat) && is_numeric($decoded->iat) ? (int) $decoded->iat : 0;
        if ($iat <= 0 || $iat > ($now + self::CLOCK_SKEW_LEEWAY_SECONDS)) {
            throw new FirebaseVerificationException(
                'invalid_iat',
                'Waktu penerbitan token Google tidak valid.'
            );
        }

        $authTime = isset($decoded->auth_time) && is_numeric($decoded->auth_time) ? (int) $decoded->auth_time : 0;
        if ($authTime <= 0 || $authTime > ($now + self::CLOCK_SKEW_LEEWAY_SECONDS)) {
            throw new FirebaseVerificationException(
                'invalid_auth_time',
                'Waktu autentikasi token Google tidak valid.'
            );
        }

        $uid = is_string($decoded->sub ?? null) ? trim($decoded->sub) : '';
        if ($uid === '' || strlen($uid) > 128) {
            throw new FirebaseVerificationException(
                'invalid_subject',
                'Identitas pengguna Firebase tidak valid.'
            );
        }

        $email = is_string($decoded->email ?? null) ? strtolower(trim($decoded->email)) : '';
        $emailVerified = ($decoded->email_verified ?? false) === true;
        if ($email === '' || filter_var($email, FILTER_VALIDATE_EMAIL) === false || !$emailVerified) {
            throw new FirebaseVerificationException(
                'email_not_verified',
                'Akun Google harus memiliki alamat email yang terverifikasi.',
                403
            );
        }

        $firebaseClaim = is_object($decoded->firebase ?? null) ? $decoded->firebase : null;
        $provider = is_string($firebaseClaim->sign_in_provider ?? null)
            ? $firebaseClaim->sign_in_provider
            : '';

        if ($provider !== self::ALLOWED_PROVIDER) {
            throw new FirebaseVerificationException(
                'provider_not_allowed',
                'Hanya autentikasi melalui akun Google yang diizinkan.',
                403
            );
        }

        $rawName = is_string($decoded->name ?? null) ? trim($decoded->name) : '';
        $name = $rawName !== '' ? mb_substr($rawName, 0, 100) : explode('@', $email)[0];
        $picture = is_string($decoded->picture ?? null) && trim($decoded->picture) !== ''
            ? trim($decoded->picture)
            : null;

        return new VerifiedFirebaseToken(
            uid: $uid,
            email: $email,
            emailVerified: true,
            name: $name,
            picture: $picture,
            signInProvider: $provider,
            authTime: $authTime,
            issuedAt: $iat,
            expiresAt: $exp,
        );
    }

    /**
     * @return array<string, mixed>
     */
    private function decodeHeader(string $encodedHeader): array
    {
        $decoded = base64_decode(strtr($encodedHeader, '-_', '+/'), true);
        if ($decoded === false) {
            throw new FirebaseVerificationException(
                'invalid_token_header',
                'Header token Google tidak valid.'
            );
        }

        $header = json_decode($decoded, true);
        if (!is_array($header)) {
            throw new FirebaseVerificationException(
                'invalid_token_header',
                'Header token Google tidak valid.'
            );
        }

        return $header;
    }

    private function resolveCertificateForKid(string $kid): ?string
    {
        $certs = $this->loadCertificates(false);
        if (isset($certs[$kid]) && is_string($certs[$kid])) {
            return $certs[$kid];
        }

        // Refresh terkontrol sekali jika Google melakukan rotasi kunci publik
        $refreshed = $this->loadCertificates(true);

        return isset($refreshed[$kid]) && is_string($refreshed[$kid]) ? $refreshed[$kid] : null;
    }

    /**
     * @return array<string, string>
     */
    private function loadCertificates(bool $forceRefresh): array
    {
        if ($this->certificateLoader !== null) {
            return ($this->certificateLoader)($forceRefresh);
        }

        if (!$forceRefresh) {
            $cached = Cache::get(self::CACHE_KEY);
            if (is_array($cached) && !empty($cached)) {
                return $cached;
            }
        }

        $verifyOption = $this->resolveTlsVerifyOption();

        try {
            $response = Http::withOptions(['verify' => $verifyOption])
                ->timeout($this->httpTimeout)
                ->acceptJson()
                ->get(self::GOOGLE_CERTS_URL);
        } catch (Throwable $e) {
            Log::error('Firebase Google public key fetch failed.', [
                'exception' => get_class($e),
                'error' => $this->sanitizeErrorMessage($e->getMessage()),
                'verify_mode' => is_string($verifyOption) ? 'ca_bundle_file' : 'system_ca',
                'timeout' => $this->httpTimeout,
            ]);

            throw new FirebaseVerificationException(
                'certs_fetch_failed',
                'Tidak dapat menghubungi layanan verifikasi kunci publik Google saat ini.',
                503
            );
        }

        if (!$response->successful()) {
            Log::warning('Firebase Google public key endpoint returned non-2xx response.', [
                'http_status' => $response->status(),
            ]);

            throw new FirebaseVerificationException(
                'certs_fetch_failed',
                'Layanan verifikasi kunci publik Google mengembalikan respons tidak valid.',
                503
            );
        }

        $rawCerts = $response->json();
        $validCerts = $this->filterValidCertificates($rawCerts);

        if (empty($validCerts)) {
            Log::warning('Firebase Google public key payload is empty or invalid.', [
                'http_status' => $response->status(),
            ]);

            throw new FirebaseVerificationException(
                'certs_empty',
                'Daftar sertifikat verifikasi Google tidak valid atau kosong.',
                503
            );
        }

        $ttl = $this->parseMaxAge((string) $response->header('Cache-Control'));
        Cache::put(self::CACHE_KEY, $validCerts, $ttl);

        return $validCerts;
    }

    /**
     * Menentukan opsi TLS `verify` Guzzle secara aman (TIDAK PERNAH mengembalikan false).
     *
     * @return string|bool
     */
    private function resolveTlsVerifyOption(): string|bool
    {
        // 1. Jika FIREBASE_CA_BUNDLE diset eksplisit di env/config, wajib valid dan dapat dibaca (fail closed)
        if ($this->configuredCaBundle !== null) {
            if (!is_file($this->configuredCaBundle) || !is_readable($this->configuredCaBundle)) {
                Log::error('Configured FIREBASE_CA_BUNDLE is missing or unreadable.', [
                    'configured' => true,
                ]);

                throw new FirebaseVerificationException(
                    'certs_ca_bundle_invalid',
                    'Konfigurasi sertifikat CA verifikasi Google pada server tidak dapat dibaca.',
                    500
                );
            }

            return $this->configuredCaBundle;
        }

        // 2. Hormati CURL_CA_BUNDLE / SSL_CERT_FILE dari environment jika tersedia dan dapat dibaca
        foreach (['CURL_CA_BUNDLE', 'SSL_CERT_FILE'] as $envKey) {
            $envPath = getenv($envKey);
            if (is_string($envPath) && trim($envPath) !== '') {
                $candidate = trim($envPath);
                if (is_file($candidate) && is_readable($candidate)) {
                    return $candidate;
                }
            }
        }

        // 3. Gunakan curl.cainfo / openssl.cafile dari php.ini jika valid
        foreach (['curl.cainfo', 'openssl.cafile'] as $iniKey) {
            $iniPath = ini_get($iniKey);
            if (is_string($iniPath) && trim($iniPath) !== '') {
                $candidate = trim($iniPath);
                if (is_file($candidate) && is_readable($candidate)) {
                    return $candidate;
                }
            }
        }

        // 4. Default aman: aktifkan verifikasi CA sistem
        return true;
    }

    /**
     * @param  mixed  $rawCerts
     * @return array<string, string>
     */
    private function filterValidCertificates(mixed $rawCerts): array
    {
        if (!is_array($rawCerts)) {
            return [];
        }

        $valid = [];
        foreach ($rawCerts as $kid => $pem) {
            if (
                is_string($kid) &&
                trim($kid) !== '' &&
                is_string($pem) &&
                (str_contains($pem, 'BEGIN CERTIFICATE') || str_contains($pem, 'BEGIN PUBLIC KEY'))
            ) {
                $valid[$kid] = $pem;
            }
        }

        return $valid;
    }

    private function parseMaxAge(string $cacheControl): int
    {
        if (preg_match('/max-age=(\d+)/i', $cacheControl, $matches)) {
            return max(300, min(86400, (int) $matches[1]));
        }

        return 3600;
    }

    private function sanitizeErrorMessage(string $message): string
    {
        $clean = preg_replace('#://[^@\s]+@#', '://<redacted>@', $message) ?? $message;

        return mb_substr(trim($clean), 0, 300);
    }
}
