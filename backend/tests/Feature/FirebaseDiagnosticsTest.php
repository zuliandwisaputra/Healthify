<?php

namespace Tests\Feature;

use App\Contracts\FirebaseTokenVerifier;
use App\Services\Firebase\KreaitFirebaseTokenVerifier;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\Client\ConnectionException;
use Illuminate\Support\Facades\Http;
use Kreait\Firebase\Contract\Auth;
use Kreait\Firebase\Exception\Auth\FailedToVerifyToken;
use Mockery;
use Tests\TestCase;

class FirebaseDiagnosticsTest extends TestCase
{
    use RefreshDatabase;

    private function rejectingFirebase(string $reason): void
    {
        $auth = Mockery::mock(Auth::class);
        $auth->shouldReceive('verifyIdToken')->andThrow(new FailedToVerifyToken($reason));
        $this->app->instance(FirebaseTokenVerifier::class, new KreaitFirebaseTokenVerifier($auth));
    }

    public function test_debug_mode_shows_the_real_reason_token_was_rejected(): void
    {
        config(['app.debug' => true]);
        $this->rejectingFirebase('The token is expired.');

        $this->postJson('/api/auth/firebase', ['id_token' => 'token'])
            ->assertUnauthorized()
            ->assertJsonPath('message', 'Login Google tidak valid. Detail: The token is expired.');
    }

    public function test_production_hides_the_reason(): void
    {
        config(['app.debug' => false]);
        $this->rejectingFirebase('The token is expired.');

        $this->postJson('/api/auth/firebase', ['id_token' => 'token'])
            ->assertUnauthorized()
            ->assertJsonPath('message', 'Login Google tidak valid. Silakan coba lagi.');
    }

    public function test_check_command_reports_missing_credentials(): void
    {
        config(['firebase.projects.app.credentials' => null]);
        Http::fake(['*' => Http::response('{}', 200, ['Date' => now()->toRfc7231String()])]);

        $this->artisan('healthify:check-firebase')
            ->expectsOutputToContain('FIREBASE_CREDENTIALS belum diisi')
            ->expectsOutputToContain('PHP bisa mengakses HTTPS Google')
            ->expectsOutputToContain('Jam laptop sinkron')
            ->assertFailed();
    }

    public function test_check_command_reports_ssl_problem_on_windows(): void
    {
        config(['firebase.projects.app.credentials' => null]);
        Http::fake(fn () => throw new ConnectionException(
            'cURL error 60: SSL certificate problem: unable to get local issuer certificate',
        ));

        $this->artisan('healthify:check-firebase')
            ->expectsOutputToContain('cURL error 60')
            ->expectsOutputToContain('cacert.pem')
            ->assertFailed();
    }

    public function test_check_command_detects_wrong_windows_timezone(): void
    {
        config(['firebase.projects.app.credentials' => null]);
        Http::fake(['*' => Http::response('{}', 200, [
            'Date' => now()->subHours(7)->subSeconds(15)->toRfc7231String(),
        ])]);

        $this->artisan('healthify:check-firebase')
            ->expectsOutputToContain('(± 7 jam)')
            ->expectsOutputToContain('Zona waktu Windows salah')
            ->assertFailed();
    }
}
