<?php

namespace App\Services\Payment;

use RuntimeException;

class MidtransException extends RuntimeException
{
    public function __construct(
        public readonly int $httpStatus,
        public readonly string $errorCode,
        string $message,
        public readonly bool $isNetworkOrTimeout = false,
        public readonly array $context = [],
    ) {
        parent::__construct($message);
    }
}
