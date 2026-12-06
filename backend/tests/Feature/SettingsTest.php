<?php

namespace Tests\Feature;

use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class SettingsTest extends TestCase
{
    use RefreshDatabase;

    public function test_guest_cannot_read_settings(): void
    {
        $this->getJson('/api/settings')->assertUnauthorized();
    }

    public function test_settings_are_created_with_prd_defaults(): void
    {
        $user = User::factory()->create();
        Sanctum::actingAs($user);

        $this->getJson('/api/settings')
            ->assertOk()
            ->assertJsonPath('data.step_goal', 8000)
            ->assertJsonPath('data.water_goal_ml', 2000)
            ->assertJsonPath('data.sleep_goal_min', 480)
            ->assertJsonPath('data.wake_start', '07:00')
            ->assertJsonPath('data.fasting_enabled', false)
            ->assertJsonPath('data.share_metrics', ['score', 'steps']);

        $this->assertDatabaseCount('user_settings', 1);
    }

    public function test_user_updates_daily_goals(): void
    {
        $user = User::factory()->create();
        Sanctum::actingAs($user);

        $this->putJson('/api/settings', ['step_goal' => 10000, 'water_goal_ml' => 2500])
            ->assertOk()
            ->assertJsonPath('data.step_goal', 10000)
            ->assertJsonPath('data.water_goal_ml', 2500);

        $this->assertDatabaseHas('user_settings', [
            'user_id' => $user->id,
            'step_goal' => 10000,
            'water_goal_ml' => 2500,
            'sleep_goal_min' => 480,
        ]);
    }

    public function test_fasting_mode_requires_sahur_and_iftar_time(): void
    {
        Sanctum::actingAs(User::factory()->create());

        $this->putJson('/api/settings', ['fasting_enabled' => true, 'sahur_time' => null, 'iftar_time' => null])
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['sahur_time', 'iftar_time']);
    }

    public function test_step_goal_must_be_realistic(): void
    {
        Sanctum::actingAs(User::factory()->create());

        $this->putJson('/api/settings', ['step_goal' => 10])
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['step_goal' => 'Target langkah harus antara 1000 sampai 50000.']);
    }

    public function test_only_known_metrics_can_be_shared(): void
    {
        Sanctum::actingAs(User::factory()->create());

        $this->putJson('/api/settings', ['share_metrics' => ['score', 'emergency_card']])
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['share_metrics.1']);
    }
}
