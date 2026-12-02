<?php

namespace App\Exceptions;

use App\Support\ApiResponse;
use Exception;
use Illuminate\Http\JsonResponse;
use Throwable;

/**
 * Firebase ID token tidak valid → HTTP 401 dengan format respons seragam.
 */
class InvalidFirebaseTokenException extends Exception
{
    public function __construct(string $message = 'Login Google tidak valid. Silakan coba lagi.', ?Throwable $previous = null)
    {
        parent::__construct($message, 0, $previous);
    }

    public function render(): JsonResponse
    {
        return ApiResponse::error($this->getMessage(), 401);
    }
}
