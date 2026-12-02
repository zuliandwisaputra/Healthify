<?php

namespace App\Support;

use Illuminate\Http\JsonResponse;

/**
 * Format respons API seragam Healthify (PRD bagian 7):
 * { "success": true|false, "data": ..., "message": "..." }.
 *
 * Error validasi tetap memakai format 422 bawaan Laravel.
 */
class ApiResponse
{
    /**
     * Respons berhasil.
     */
    public static function success(mixed $data = null, string $message = 'OK', int $status = 200): JsonResponse
    {
        return response()->json([
            'success' => true,
            'data' => $data,
            'message' => $message,
        ], $status);
    }

    /**
     * Respons gagal yang bukan error validasi (mis. kode undangan salah).
     */
    public static function error(string $message, int $status = 400, mixed $data = null): JsonResponse
    {
        return response()->json([
            'success' => false,
            'data' => $data,
            'message' => $message,
        ], $status);
    }
}
