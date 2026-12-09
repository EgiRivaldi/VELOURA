<?php

namespace App\Services\Auth;

class VerifiedFirebaseToken
{
    public function __construct(
        public readonly string $uid,
        public readonly string $email,
        public readonly bool $emailVerified,
        public readonly string $name,
        public readonly ?string $picture,
        public readonly string $signInProvider,
        public readonly int $authTime,
        public readonly int $issuedAt,
        public readonly int $expiresAt,
    ) {
    }
}
