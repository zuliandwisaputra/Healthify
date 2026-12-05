<?php

namespace App\Providers;

use App\Contracts\FirebaseTokenVerifier;
use App\Services\Firebase\KreaitFirebaseTokenVerifier;
use Illuminate\Cache\RateLimiting\Limit;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\RateLimiter;
use Illuminate\Support\ServiceProvider;

class AppServiceProvider extends ServiceProvider
{
    /**
     * Register any application services.
     */
    public function register(): void
    {
        // Verifikasi Firebase ID token memakai kreait; di tes diganti versi palsu.
        $this->app->bind(FirebaseTokenVerifier::class, KreaitFirebaseTokenVerifier::class);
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
