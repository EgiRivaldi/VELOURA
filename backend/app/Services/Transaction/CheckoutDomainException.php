<?php

namespace App\Services\Transaction;

use RuntimeException;

class CheckoutDomainException extends RuntimeException
{
    public function __construct(
        public readonly int $statusCode,
        public readonly string $errorCode,
        string $message,
        public readonly array $data = [],
    ) {
        parent::__construct($message);
    }
}
