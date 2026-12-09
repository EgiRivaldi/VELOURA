<?php

namespace App\Services\Payment;

use Illuminate\Http\Client\ConnectionException;
use Illuminate\Http\Client\PendingRequest;
use Illuminate\Support\Facades\Http;

/**
 * Klien HTTP Midtrans Core API (Sandbox-only pada Phase 5).
 *
 * Keamanan:
 * - Menegakkan mode Sandbox secara ketat di server (menolak Production).
 * - Selalu memverifikasi sertifikat TLS (tidak pernah verify => false / withoutVerifying).
 * - Tidak pernah mencetak Server Key, Signature Secret Key, atau Authorization header ke log/exception.
 */
class MidtransClient
{
    private const MAX_QR_IMAGE_BYTES = 2097152; // 2 MB

    public function assertSandboxReady(bool $requireFeatureEnabled = true): void
    {
        if (config('midtrans.is_production') === true || config('midtrans.allow_production') === true) {
            throw new MidtransException(
                403,
                'production_blocked',
                'Mode Midtrans Production diblokir pada Phase 5. Hanya lingkungan Sandbox yang diizinkan.'
            );
        }

        if ($requireFeatureEnabled && config('midtrans.enabled') !== true) {
            throw new MidtransException(
                503,
                'midtrans_disabled',
                'Layanan pembayaran QRIS Midtrans belum diaktifkan (MIDTRANS_ENABLED=false).'
            );
        }

        $baseUrl = trim((string) config('midtrans.sandbox_base_url', 'https://api.sandbox.midtrans.com'));
        $parts = parse_url($baseUrl);
        $scheme = is_array($parts) ? strtolower((string) ($parts['scheme'] ?? '')) : '';
        $host = is_array($parts) ? strtolower((string) ($parts['host'] ?? '')) : '';
        $port = is_array($parts) ? ($parts['port'] ?? null) : null;
        $path = is_array($parts) ? (string) ($parts['path'] ?? '') : '';
        $hasUserInfo = is_array($parts) && (isset($parts['user']) || isset($parts['pass']));
        $hasQueryOrFragment = is_array($parts) && (isset($parts['query']) || isset($parts['fragment']));
        $allowedSandboxHosts = array_map(
            'strtolower',
            (array) config('midtrans.allowed_sandbox_hosts', ['api.sandbox.midtrans.com'])
        );

        if (
            !is_array($parts)
            || $scheme !== 'https'
            || $hasUserInfo
            || $hasQueryOrFragment
            || $host === ''
            || ($port !== null && (int) $port !== 443)
            || ($path !== '' && $path !== '/')
            || !in_array($host, $allowedSandboxHosts, true)
        ) {
            throw new MidtransException(
                403,
                'invalid_sandbox_endpoint',
                'Endpoint Midtrans wajib menggunakan HTTPS exact hostname Sandbox resmi Midtrans.'
            );
        }

        $serverKey = trim((string) config('midtrans.server_key', ''));
        if ($serverKey === '') {
            throw new MidtransException(
                503,
                'missing_server_key',
                'Konfigurasi MIDTRANS_SERVER_KEY belum tersedia pada server.'
            );
        }
    }

    /**
     * POST /v2/charge (Dynamic QRIS). Tidak melakukan retry otomatis buta.
     */
    public function chargeQris(
        string $gatewayOrderId,
        int $grossAmount,
        string $acquirer = 'gopay',
        ?array $customExpiry = null,
        ?array $customerDetails = null
    ): array {
        $this->assertSandboxReady(true);

        $payload = [
            'payment_type' => 'qris',
            'transaction_details' => [
                'order_id' => $gatewayOrderId,
                'gross_amount' => $grossAmount,
            ],
            'qris' => [
                'acquirer' => $acquirer !== '' ? $acquirer : 'gopay',
            ],
        ];

        if ($customExpiry !== null && !empty($customExpiry)) {
            $payload['custom_expiry'] = $customExpiry;
        }
        if ($customerDetails !== null && !empty($customerDetails)) {
            $payload['customer_details'] = $customerDetails;
        }

        try {
            $response = $this->baseRequest()
                ->post($this->endpoint('/v2/charge'), $payload);
        } catch (ConnectionException) {
            throw new MidtransException(
                504,
                'gateway_timeout_or_unreachable',
                'Koneksi ke Midtrans terputus atau timeout saat membuat QRIS.',
                true
            );
        }

        return $this->decodeMidtransJson($response->status(), $response->body(), 'charge');
    }

    /**
     * GET /v2/{order_id}/status (Otoritatif, aman di-retry sekali untuk gangguan koneksi sementara).
     *
     * @return array{http_status: int, body: array<string, mixed>, not_found: bool}
     */
    public function getStatus(string $gatewayOrderId): array
    {
        // Get Status tetap diizinkan saat MIDTRANS_ENABLED=false untuk rekonsiliasi transaksi existing
        $this->assertSandboxReady(false);

        $encodedOrderId = rawurlencode($gatewayOrderId);
        $url = $this->endpoint("/v2/{$encodedOrderId}/status");

        try {
            $response = $this->baseRequest()
                ->retry(1, 200, fn ($e) => $e instanceof ConnectionException, false)
                ->get($url);
        } catch (ConnectionException) {
            throw new MidtransException(
                503,
                'gateway_unreachable',
                'Tidak dapat menghubungi layanan status pembayaran Midtrans saat ini.',
                true
            );
        }

        $httpStatus = $response->status();
        if ($httpStatus >= 300 && $httpStatus < 400) {
            throw new MidtransException(
                502,
                'gateway_redirect_blocked',
                'Redirect pada endpoint status Midtrans ditolak demi keamanan.'
            );
        }

        $decoded = json_decode($response->body(), true);
        if (!is_array($decoded)) {
            if ($httpStatus === 404) {
                return ['http_status' => 404, 'body' => ['status_code' => '404'], 'not_found' => true];
            }
            throw new MidtransException(
                502,
                'invalid_gateway_response',
                'Respons status Midtrans tidak berformat JSON yang valid.'
            );
        }

        $midtransCode = (string) ($decoded['status_code'] ?? $httpStatus);
        if ($httpStatus === 404 || $midtransCode === '404') {
            return ['http_status' => $httpStatus, 'body' => $decoded, 'not_found' => true];
        }

        if ($httpStatus === 401 || $midtransCode === '401') {
            throw new MidtransException(
                502,
                'gateway_auth_failed',
                'Autentikasi Server Key Midtrans Sandbox ditolak oleh gateway.'
            );
        }

        if ($httpStatus >= 500 || str_starts_with($midtransCode, '5')) {
            throw new MidtransException(
                503,
                'gateway_server_error',
                'Layanan Midtrans sedang mengalami gangguan sementara.',
                true
            );
        }

        return ['http_status' => $httpStatus, 'body' => $decoded, 'not_found' => false];
    }

    /**
     * POST /v2/{order_id}/cancel (Tidak melakukan retry otomatis buta).
     */
    public function cancelTransaction(string $gatewayOrderId): array
    {
        $this->assertSandboxReady(false);

        $encodedOrderId = rawurlencode($gatewayOrderId);
        try {
            $response = $this->baseRequest()
                ->post($this->endpoint("/v2/{$encodedOrderId}/cancel"));
        } catch (ConnectionException) {
            throw new MidtransException(
                503,
                'gateway_unreachable',
                'Tidak dapat menghubungi Midtrans untuk membatalkan transaksi.',
                true
            );
        }

        return $this->decodeMidtransJson($response->status(), $response->body(), 'cancel');
    }

    /**
     * POST /v2/{order_id}/expire (Tidak melakukan retry otomatis buta).
     */
    public function expireTransaction(string $gatewayOrderId): array
    {
        $this->assertSandboxReady(false);

        $encodedOrderId = rawurlencode($gatewayOrderId);
        try {
            $response = $this->baseRequest()
                ->post($this->endpoint("/v2/{$encodedOrderId}/expire"));
        } catch (ConnectionException) {
            throw new MidtransException(
                503,
                'gateway_unreachable',
                'Tidak dapat menghubungi Midtrans untuk mengkedaluwarsakan transaksi.',
                true
            );
        }

        return $this->decodeMidtransJson($response->status(), $response->body(), 'expire');
    }

    /**
     * Ambil gambar QRIS dari URL resmi Midtrans dengan proteksi SSRF ketat:
     * - Hanya HTTPS dan port 443 (atau default HTTPS)
     * - Tanpa userinfo dalam URL
     * - Exact hostname matching terhadap allowlist Sandbox resmi Midtrans
     * - Validasi pola path QRIS Midtrans (v2 & v4) tanpa path traversal
     * - Redirect dinonaktifkan (menolak 3xx)
     * - Validasi Content-Type image/*, magic bytes gambar, & ukuran <= 2 MB
     * - Tidak mengirim Server Key ke endpoint gambar publik
     *
     * @return array{bytes: string, content_type: string}
     */
    public function fetchQrImage(string $qrUrl): array
    {
        $trimmed = trim($qrUrl);
        $this->assertAllowedQrUrl($trimmed);

        try {
            $request = Http::accept('image/png,image/jpeg,image/webp,*/*')
                ->connectTimeout((int) config('midtrans.connect_timeout', 5))
                ->timeout((int) config('midtrans.request_timeout', 15))
                ->withOptions($this->tlsOptions(allowRedirects: false));

            $response = $request->get($trimmed);
        } catch (ConnectionException) {
            throw new MidtransException(
                503,
                'qr_fetch_failed',
                'Gagal mengunduh gambar QRIS dari server Midtrans.',
                true
            );
        }

        if ($response->status() >= 300 && $response->status() < 400) {
            throw new MidtransException(
                502,
                'qr_redirect_blocked',
                'Redirect pada endpoint gambar QRIS ditolak demi keamanan.'
            );
        }

        if ($response->status() !== 200) {
            throw new MidtransException(
                502,
                'qr_fetch_invalid_status',
                'Server Midtrans tidak mengembalikan gambar QRIS yang valid.'
            );
        }

        $contentType = strtolower(trim(explode(';', (string) $response->header('Content-Type'))[0]));
        if (!in_array($contentType, ['image/png', 'image/jpeg', 'image/webp'], true)) {
            throw new MidtransException(
                502,
                'qr_invalid_content_type',
                'Tipe konten gambar QRIS dari gateway tidak valid.'
            );
        }

        $bytes = $response->body();
        if ($bytes === '' || strlen($bytes) > self::MAX_QR_IMAGE_BYTES) {
            throw new MidtransException(
                502,
                'qr_invalid_size',
                'Ukuran gambar QRIS tidak valid atau melebihi batas keamanan.'
            );
        }

        if (!$this->hasValidImageMagicBytes($bytes, $contentType)) {
            throw new MidtransException(
                502,
                'qr_invalid_image_content',
                'Konten biner gambar QRIS tidak valid.'
            );
        }

        return [
            'bytes' => $bytes,
            'content_type' => $contentType,
        ];
    }

    /**
     * Validasi URL QRIS terhadap allowlist host Sandbox resmi, skema HTTPS, port, dan pola path QRIS.
     */
    public function assertAllowedQrUrl(string $url): void
    {
        $parts = parse_url($url);
        if (!is_array($parts)) {
            throw new MidtransException(
                403,
                'qr_host_not_allowed',
                'URL gambar QRIS tidak valid.'
            );
        }

        $scheme = strtolower((string) ($parts['scheme'] ?? ''));
        $host = strtolower((string) ($parts['host'] ?? ''));
        $port = $parts['port'] ?? null;
        $path = (string) ($parts['path'] ?? '');
        $hasUserInfo = isset($parts['user']) || isset($parts['pass']);
        $allowedHosts = array_map('strtolower', (array) config('midtrans.allowed_qr_hosts', []));

        if (
            $scheme !== 'https'
            || $hasUserInfo
            || $host === ''
            || ($port !== null && (int) $port !== 443)
            || !in_array($host, $allowedHosts, true)
        ) {
            throw new MidtransException(
                403,
                'qr_host_not_allowed',
                'URL gambar QRIS tidak berasal dari host Midtrans yang diizinkan.'
            );
        }

        if (
            $path === ''
            || str_contains($path, '..')
            || !preg_match('#^/(?:v2|v4)/qris/(?:[a-z0-9_-]+/)*[A-Za-z0-9._-]+/qr-code$#', $path)
        ) {
            throw new MidtransException(
                403,
                'qr_path_not_allowed',
                'Path URL gambar QRIS tidak sesuai dengan pola resmi Midtrans.'
            );
        }
    }

    private function hasValidImageMagicBytes(string $bytes, string $contentType): bool
    {
        return match ($contentType) {
            'image/png' => str_starts_with($bytes, "\x89PNG\r\n\x1a\n"),
            'image/jpeg' => str_starts_with($bytes, "\xFF\xD8\xFF"),
            'image/webp' => strlen($bytes) >= 12
                && substr($bytes, 0, 4) === 'RIFF'
                && substr($bytes, 8, 4) === 'WEBP',
            default => false,
        };
    }

    private function baseRequest(): PendingRequest
    {
        $serverKey = trim((string) config('midtrans.server_key', ''));

        return Http::withBasicAuth($serverKey, '')
            ->acceptJson()
            ->asJson()
            ->connectTimeout((int) config('midtrans.connect_timeout', 5))
            ->timeout((int) config('midtrans.request_timeout', 15))
            ->withOptions($this->tlsOptions(allowRedirects: false));
    }

    private function endpoint(string $path): string
    {
        $base = rtrim((string) config('midtrans.sandbox_base_url', 'https://api.sandbox.midtrans.com'), '/');
        return $base . '/' . ltrim($path, '/');
    }

    private function tlsOptions(bool $allowRedirects = false): array
    {
        $caBundle = trim((string) config('midtrans.ca_bundle', ''));
        $verify = true;

        if ($caBundle !== '') {
            if (!is_file($caBundle) || !is_readable($caBundle)) {
                throw new MidtransException(
                    500,
                    'unreadable_ca_bundle',
                    'File sertifikat CA bundle Midtrans tidak dapat dibaca.'
                );
            }
            $verify = $caBundle;
        }

        return [
            'verify' => $verify,
            'allow_redirects' => $allowRedirects,
        ];
    }

    private function decodeMidtransJson(int $httpStatus, string $rawBody, string $operation): array
    {
        if ($httpStatus >= 300 && $httpStatus < 400) {
            throw new MidtransException(
                502,
                'gateway_redirect_blocked',
                "Redirect pada operasi Midtrans {$operation} ditolak demi keamanan."
            );
        }

        $decoded = json_decode($rawBody, true);
        if (!is_array($decoded)) {
            throw new MidtransException(
                502,
                'invalid_gateway_response',
                "Respons Midtrans pada operasi {$operation} tidak berformat JSON yang valid."
            );
        }

        $statusCode = (string) ($decoded['status_code'] ?? $httpStatus);
        if ($httpStatus === 401 || $statusCode === '401') {
            throw new MidtransException(
                502,
                'gateway_auth_failed',
                'Autentikasi Server Key Midtrans Sandbox ditolak.'
            );
        }

        if ($httpStatus >= 500 || str_starts_with($statusCode, '5')) {
            throw new MidtransException(
                503,
                'gateway_server_error',
                'Layanan Midtrans sedang mengalami gangguan sementara.',
                true
            );
        }

        return [
            'http_status' => $httpStatus,
            'status_code' => $statusCode,
            'body' => $decoded,
        ];
    }
}
