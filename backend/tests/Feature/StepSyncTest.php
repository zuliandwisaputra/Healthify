<?php

namespace Tests\Feature;

use App\Models\DailyLog;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class StepSyncTest extends TestCase
{
    use RefreshDatabase;

    private User $user;

    protected function setUp(): void
    {
        parent::setUp();
        $this->travelTo(now()->setDate(2026, 12, 3)->setTime(10, 0));
        $this->user = User::factory()->create();
        Sanctum::actingAs($this->user);
    }

    public function test_step_deltas_accumulate_on_todays_log(): void
    {
        $this->postJson('/api/steps/sync', ['steps_delta' => 1200])
            ->assertOk()
            ->assertJsonPath('data.steps', 1200);

        $this->postJson('/api/steps/sync', ['steps_delta' => 800])
            ->assertOk()
            ->assertJsonPath('data.steps', 2000);

        $this->assertDatabaseHas('daily_logs', [
            'user_id' => $this->user->id,
            'log_date' => '2026-12-03',
            'steps' => 2000,
        ]);
    }

    public function test_daily_steps_are_capped(): void
    {
        DailyLog::factory()->for($this->user)->create(['log_date' => '2026-12-03', 'steps' => 99500]);

        $this->postJson('/api/steps/sync', ['steps_delta' => 1000])
            ->assertOk()
            ->assertJsonPath('data.steps', 100000);
    }

    public function test_delta_must_be_positive(): void
    {
        $this->postJson('/api/steps/sync', ['steps_delta' => 0])
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['steps_delta' => 'Tambahan langkah harus antara 1 sampai 30000.']);
    }
}
