<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Support\ApiResponse;
use Illuminate\Http\JsonResponse;

/**
 * GET /api/ping — bukti aplikasi Flutter bisa menjangkau Laravel (Fase 0).
 * Tidak butuh login.
 */
class PingController extends Controller
{
    public function __invoke(): JsonResponse
    {
        return ApiResponse::success([
            'app' => config('app.name'),
            'laravel' => app()->version(),
            'time' => now()->toIso8601String(),
        ], 'Server Healthify aktif.');
    }
}
