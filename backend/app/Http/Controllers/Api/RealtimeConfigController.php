<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Support\ApiResponse;
use Illuminate\Http\JsonResponse;

class RealtimeConfigController extends Controller
{
    /**
     * GET /api/realtime/config — WebSocket: kunci publik & port Reverb untuk
     * aplikasi (host = alamat API yang sama). Secret tetap hanya di server.
     */
    public function __invoke(): JsonResponse
    {
        $key = config('broadcasting.connections.reverb.key');

        return ApiResponse::success([
            'enabled' => config('broadcasting.default') === 'reverb' && filled($key),
            'key' => $key,
            'port' => (int) config('broadcasting.connections.reverb.options.port'),
            'scheme' => config('broadcasting.connections.reverb.options.scheme'),
        ]);
    }
}
