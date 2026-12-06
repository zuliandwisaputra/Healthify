<?php

namespace Tests\Feature;

use App\Models\FcmToken;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class FcmTokenTest extends TestCase
{
    use RefreshDatabase;

    public function test_user_registers_device_token(): void
    {
        $user = User::factory()->create();
        Sanctum::actingAs($user);

        $this->postJson('/api/fcm-tokens', ['token' => 'token-hp-sari', 'device_name' => 'SM A556E'])
            ->assertCreated()
            ->assertJsonPath('data.device_name', 'SM A556E');

        $this->assertDatabaseHas('fcm_tokens', ['user_id' => $user->id, 'token' => 'token-hp-sari']);
    }

    public function test_registering_same_token_again_is_idempotent(): void
    {
        $user = User::factory()->create();
        Sanctum::actingAs($user);

        $this->postJson('/api/fcm-tokens', ['token' => 'token-hp-sari'])->assertCreated();
        $this->postJson('/api/fcm-tokens', ['token' => 'token-hp-sari'])->assertOk();

        $this->assertSame(1, FcmToken::query()->count());
    }

    public function test_token_moves_to_the_account_that_logs_in_on_the_same_phone(): void
    {
        $sari = User::factory()->create();
        $dinda = User::factory()->create();
        FcmToken::factory()->for($sari)->create(['token' => 'hp-bersama']);
        Sanctum::actingAs($dinda);

        $this->postJson('/api/fcm-tokens', ['token' => 'hp-bersama'])->assertOk();

        $this->assertDatabaseHas('fcm_tokens', ['token' => 'hp-bersama', 'user_id' => $dinda->id]);
        $this->assertSame(0, $sari->fcmTokens()->count());
    }

    public function test_token_is_required(): void
    {
        Sanctum::actingAs(User::factory()->create());

        $this->postJson('/api/fcm-tokens', [])
            ->assertUnprocessable()
            ->assertJsonValidationErrors('token');
    }

    public function test_logout_deletes_own_token(): void
    {
        $user = User::factory()->create();
        FcmToken::factory()->for($user)->create(['token' => 'abc:APA91b-xyz']);
        Sanctum::actingAs($user);

        $this->deleteJson('/api/fcm-tokens/abc:APA91b-xyz')->assertOk();

        $this->assertDatabaseMissing('fcm_tokens', ['token' => 'abc:APA91b-xyz']);
    }

    public function test_cannot_delete_another_users_token(): void
    {
        $owner = User::factory()->create();
        FcmToken::factory()->for($owner)->create(['token' => 'milik-orang-lain']);
        Sanctum::actingAs(User::factory()->create());

        $this->deleteJson('/api/fcm-tokens/milik-orang-lain')->assertNotFound();

        $this->assertDatabaseHas('fcm_tokens', ['token' => 'milik-orang-lain']);
    }

    public function test_guest_cannot_register_token(): void
    {
        $this->postJson('/api/fcm-tokens', ['token' => 'x'])->assertUnauthorized();
    }
}
