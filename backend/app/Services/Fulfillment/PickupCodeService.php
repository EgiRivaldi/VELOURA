<?php

namespace App\Services\Fulfillment;

use App\Models\Order;
use Illuminate\Support\Facades\Crypt;

/**
 * Generator & verifier Pickup Code kriptografis untuk sistem Click & Collect VELOURA.
 *
 * Keamanan:
 * - Menggunakan CSPRNG random_int() dengan alfabet tanpa karakter ambigu (32^6 > 1 miliar kombinasi).
 * - Menyimpan digest HMAC-SHA256 unik (pickup_code_hash) untuk pencarian & validasi konstan.
 * - Menyimpan ciphertext terenkripsi (pickup_code_encrypted) untuk tampilan ulang kepada Customer pemilik pesanan.
 * - Tidak pernah mencetak kode mentah ke log.
 */
class PickupCodeService
{
    private const ALPHABET = '23456789ABCDEFGHJKLMNPQRSTUVWXYZ';
    private const CODE_LENGTH = 6;
    private const MAX_COLLISION_ATTEMPTS = 10;

    public function normalize(string $rawCode): string
    {
        return strtoupper(trim($rawCode));
    }

    /**
     * Format kode baru VELOURA (VLR-XXXXXX) sekaligus tetap mendukung kode historis TWL-XXXXXX.
     */
    public function isValidFormat(string $rawCode): bool
    {
        $normalized = $this->normalize($rawCode);
        return (bool) preg_match('/^(?:VLR|TWL)-[A-Z0-9]{6,10}$/', $normalized);
    }

    public function hash(string $rawCode): string
    {
        $normalized = $this->normalize($rawCode);
        return hash_hmac('sha256', $normalized, $this->hmacKey());
    }

    public function encrypt(string $rawCode): string
    {
        return Crypt::encryptString($this->normalize($rawCode));
    }

    public function decrypt(?string $encrypted): ?string
    {
        if ($encrypted === null || trim($encrypted) === '') {
            return null;
        }

        try {
            return Crypt::decryptString($encrypted);
        } catch (\Throwable) {
            return null;
        }
    }

    /**
     * Menghasilkan pasangan kode unik baru (VLR-XXXXXX) beserta hash & ciphertext.
     *
     * @return array{code: string, hash: string, encrypted: string}
     */
    public function generateUnique(): array
    {
        $alphabetLen = strlen(self::ALPHABET);

        for ($attempt = 0; $attempt < self::MAX_COLLISION_ATTEMPTS; $attempt++) {
            $suffix = '';
            for ($i = 0; $i < self::CODE_LENGTH; $i++) {
                $suffix .= self::ALPHABET[random_int(0, $alphabetLen - 1)];
            }
            $code = 'VLR-' . $suffix;
            $hash = $this->hash($code);

            $exists = Order::where('pickup_code_hash', $hash)
                ->orWhere('pickup_code', $code)
                ->exists();

            if (!$exists) {
                return [
                    'code' => $code,
                    'hash' => $hash,
                    'encrypted' => $this->encrypt($code),
                ];
            }
        }

        throw new \RuntimeException('Gagal menghasilkan Pickup Code unik setelah beberapa percobaan.');
    }

    /**
     * Verifikasi kecocokan kode terhadap satu pesanan (mendukung hash baru & kode historis TWL).
     */
    public function matchesOrder(Order $order, string $rawCode): bool
    {
        $normalized = $this->normalize($rawCode);
        if (!$this->isValidFormat($normalized)) {
            return false;
        }

        if (!empty($order->pickup_code_hash)) {
            return hash_equals((string) $order->pickup_code_hash, $this->hash($normalized));
        }

        if (!empty($order->pickup_code)) {
            return hash_equals(strtoupper((string) $order->pickup_code), $normalized);
        }

        return false;
    }

    private function hmacKey(): string
    {
        $appKey = (string) config('app.key', '');
        if ($appKey === '') {
            throw new \RuntimeException('APP_KEY wajib tersedia untuk HMAC Pickup Code.');
        }

        return 'veloura-pickup-code-v1:' . $appKey;
    }
}
