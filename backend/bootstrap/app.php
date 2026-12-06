<?php

use App\Support\ApiResponse;
use Illuminate\Auth\AuthenticationException;
use Illuminate\Foundation\Application;
use Illuminate\Foundation\Configuration\Exceptions;
use Illuminate\Foundation\Configuration\Middleware;
use Illuminate\Http\Exceptions\ThrottleRequestsException;
use Illuminate\Http\Request;
use Symfony\Component\HttpKernel\Exception\HttpExceptionInterface;

return Application::configure(basePath: dirname(__DIR__))
    ->withRouting(
        web: __DIR__.'/../routes/web.php',
        api: __DIR__.'/../routes/api.php',
        commands: __DIR__.'/../routes/console.php',
        health: '/up',
    )
    // WebSocket (Reverb): izin channel privat di POST /api/broadcasting/auth
    // memakai token Sanctum yang sama dengan REST API.
    ->withBroadcasting(
        __DIR__.'/../routes/channels.php',
        ['prefix' => 'api', 'middleware' => ['api', 'auth:sanctum']],
    )
    ->withMiddleware(function (Middleware $middleware): void {
        //
    })
    ->withExceptions(function (Exceptions $exceptions): void {
        $exceptions->shouldRenderJsonWhen(
            fn (Request $request) => $request->is('api/*') || $request->expectsJson(),
        );

        // Error umum API memakai format seragam {success, data, message} berbahasa Indonesia.
        // Error validasi (422) tetap memakai format bawaan Laravel (PRD bagian 7).
        $exceptions->render(function (AuthenticationException $e, Request $request) {
            if ($request->is('api/*')) {
                return ApiResponse::error('Sesi berakhir. Silakan masuk lagi.', 401);
            }
        });
        $exceptions->render(function (ThrottleRequestsException $e, Request $request) {
            if ($request->is('api/*')) {
                return ApiResponse::error('Terlalu banyak percobaan. Coba lagi sebentar lagi.', 429)
                    ->withHeaders($e->getHeaders());
            }
        });
        // 404 (rute/data tidak ada, atau data milik user lain) dan 403.
        $exceptions->render(function (HttpExceptionInterface $e, Request $request) {
            if (! $request->is('api/*')) {
                return null;
            }

            return match ($e->getStatusCode()) {
                404 => ApiResponse::error('Data tidak ditemukan.', 404),
                // Pesan khusus dari policy (Response::deny('...')) diteruskan apa adanya.
                403 => ApiResponse::error(
                    in_array($e->getMessage(), ['', 'This action is unauthorized.'], true)
                        ? 'Kamu tidak punya akses ke data ini.'
                        : $e->getMessage(),
                    403,
                ),
                default => null,
            };
        });
    })->create();
