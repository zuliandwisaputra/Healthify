<?php

namespace Tests\Feature;

use App\Contracts\FirebaseTokenVerifier;
use App\Exceptions\InvalidFirebaseTokenException;
use App\Models\User;
use App\Services\Firebase\FirebaseIdentity;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class AuthFirebaseTest extends TestCase
{
    use RefreshDatabase;

    /**
     * Ganti verifier asli dengan versi palsu: token "valid-<uid>" dianggap sah.
     */
    private function fakeFirebase(FirebaseIdentity $identity): void
    {
        $this->app->instance(FirebaseTokenVerifier::class, new class($identity) implements FirebaseTokenVerifier
        {
            public function __construct(private FirebaseIdentity $identity) {}

            public function verify(string $idToken): FirebaseIdentity
            {
                if ($idToken !== 'valid-token') {
                    throw new InvalidFirebaseTokenException;
                }

                return $this->identity;
            }
        });
    }

    private function identity(array $overrides = []): FirebaseIdentity
    {
        return new FirebaseIdentity(...array_merge([
            'uid' => 'firebase-uid-sari',
            'email' => 'sari@example.com',
            'name' => 'Sari Wulandari',
            'avatarUrl' => 'https://example.com/sari.png',
            'emailVerified' => true,
        ], $overrides));
    }

    public function test_first_login_creates_user_and_returns_working_sanctum_token(): void
    {
        $this->fakeFirebase($this->identity());

        $response = $this->postJson('/api/auth/firebase', [
            'id_token' => 'valid-token',
            'device_name' => 'Pixel 8',
        ]);

        $response->assertCreated()
            ->assertJsonPath('success', true)
            ->assertJsonPath('data.is_new_user', true)
            ->assertJsonPath('data.user.name', 'Sari Wulandari')
            ->assertJsonPath('data.user.email', 'sari@example.com')
            ->assertJsonPath('data.user.profile_completed', false)
            ->assertJsonMissingPath('data.user.firebase_uid');

        $this->assertDatabaseHas('users', [
            'firebase_uid' => 'firebase-uid-sari',
            'email' => 'sari@example.com',
            'avatar_url' => 'https://example.com/sari.png',
        ]);
        $this->assertDatabaseHas('personal_access_tokens', ['name' => 'Pixel 8']);

        $this->withToken($response->json('data.token'))
            ->getJson('/api/me')
            ->assertOk()
            ->assertJsonPath('data.email', 'sari@example.com');
    }

    public function test_returning_user_keeps_edited_name_and_gets_new_avatar(): void
    {
        $user = User::factory()->create([
            'firebase_uid' => 'firebase-uid-sari',
            'name' => 'Bu Sari',
            'avatar_url' => 'https://example.com/old.png',
        ]);
        $this->fakeFirebase($this->identity());

        $this->postJson('/api/auth/firebase', ['id_token' => 'valid-token'])
            ->assertOk()
            ->assertJsonPath('data.is_new_user', false)
            ->assertJsonPath('data.user.id', $user->id)
            ->assertJsonPath('data.user.name', 'Bu Sari');

        $this->assertSame('https://example.com/sari.png', $user->fresh()->avatar_url);
        $this->assertDatabaseCount('users', 1);
    }

    public function test_existing_account_with_verified_email_is_linked_to_firebase_uid(): void
    {
        $user = User::factory()->create(['firebase_uid' => null, 'email' => 'sari@example.com']);
        $this->fakeFirebase($this->identity());

        $this->postJson('/api/auth/firebase', ['id_token' => 'valid-token'])
            ->assertOk()
            ->assertJsonPath('data.user.id', $user->id);

        $this->assertSame('firebase-uid-sari', $user->fresh()->firebase_uid);
    }

    public function test_unverified_email_cannot_take_over_existing_account(): void
    {
        $user = User::factory()->create(['firebase_uid' => 'pemilik-asli', 'email' => 'sari@example.com']);
        $this->fakeFirebase($this->identity(['uid' => 'penyusup', 'emailVerified' => false]));

        $this->postJson('/api/auth/firebase', ['id_token' => 'valid-token'])
            ->assertUnauthorized()
            ->assertJsonPath('success', false);

        $this->assertSame('pemilik-asli', $user->fresh()->firebase_uid);
        $this->assertDatabaseCount('personal_access_tokens', 0);
    }

    public function test_invalid_firebase_token_is_rejected(): void
    {
        $this->fakeFirebase($this->identity());

        $this->postJson('/api/auth/firebase', ['id_token' => 'token-palsu'])
            ->assertUnauthorized()
            ->assertExactJson([
                'success' => false,
                'data' => null,
                'message' => 'Login Google tidak valid. Silakan coba lagi.',
            ]);

        $this->assertDatabaseCount('users', 0);
    }

    public function test_google_account_without_email_is_rejected(): void
    {
        $this->fakeFirebase($this->identity(['email' => null]));

        $this->postJson('/api/auth/firebase', ['id_token' => 'valid-token'])
            ->assertUnauthorized()
            ->assertJsonPath('message', 'Akun Google ini tidak memiliki email.');
    }

    public function test_id_token_is_required(): void
    {
        $this->postJson('/api/auth/firebase', [])
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['id_token' => 'Token login wajib diisi.']);
    }

    public function test_login_endpoint_is_rate_limited(): void
    {
        $this->fakeFirebase($this->identity());

        for ($i = 0; $i < 10; $i++) {
            $this->postJson('/api/auth/firebase', ['id_token' => 'token-palsu'])->assertUnauthorized();
        }

        $this->postJson('/api/auth/firebase', ['id_token' => 'token-palsu'])
            ->assertTooManyRequests()
            ->assertJsonPath('message', 'Terlalu banyak percobaan. Coba lagi sebentar lagi.');
    }

    public function test_logout_revokes_only_the_current_token(): void
    {
        $user = User::factory()->create();
        $phoneToken = $user->createToken('hp')->plainTextToken;
        $tabletToken = $user->createToken('tablet')->plainTextToken;

        $this->withToken($phoneToken)
            ->postJson('/api/auth/logout')
            ->assertOk()
            ->assertJsonPath('message', 'Logout berhasil.');

        $this->app['auth']->forgetGuards();
        $this->withToken($phoneToken)->getJson('/api/me')->assertUnauthorized();

        $this->app['auth']->forgetGuards();
        $this->withToken($tabletToken)->getJson('/api/me')->assertOk();
    }

    public function test_logout_requires_authentication(): void
    {
        $this->postJson('/api/auth/logout')
            ->assertUnauthorized()
            ->assertJsonPath('message', 'Sesi berakhir. Silakan masuk lagi.');
    }
}
