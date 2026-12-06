<?php

namespace App\Providers;

use App\Contracts\FirebaseTokenVerifier;
use App\Contracts\PushGateway;
use App\Services\Firebase\KreaitFirebaseTokenVerifier;
use App\Services\Push\KreaitPushGateway;
use Illuminate\Cache\RateLimiting\Limit;
use Illuminate\Contracts\Foundation\Application;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\RateLimiter;
use Illuminate\Support\ServiceProvider;
use Kreait\Firebase\Contract\Messaging;

class AppServiceProvider extends ServiceProvider
{
    /**
     * Register any application services.
     */
    public function register(): void
    {
        // Verifikasi Firebase ID token memakai kreait; di tes diganti versi palsu.
        $this->app->bind(FirebaseTokenVerifier::class, KreaitFirebaseTokenVerifier::class);
        // Kirim FCM memakai kreait; di tes diganti Tests\Fakes\FakePushGateway.
        // Klien Firebase dibuat saat mengirim (bukan saat colek/gabung diproses).
        $this->app->bind(PushGateway::class, fn (Application $app) => new KreaitPushGateway(
            fn () => $app->make(Messaging::class),
        ));
    }

    /**
     * Bootstrap any application services.
     */
    public function boot(): void
    {
        RateLimiter::for('auth', fn (Request $request) => Limit::perMinute(10)->by($request->ip()));
        // Cegah menebak kode undangan circle: 10 percobaan per menit per user.
        RateLimiter::for('circle-join', fn (Request $request) => Limit::perMinute(10)->by($request->user()?->id ?: $request->ip()));
    }
}
