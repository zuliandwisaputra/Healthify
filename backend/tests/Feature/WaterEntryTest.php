<?php

namespace Tests\Feature;

use App\Models\User;
use App\Models\WaterEntry;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class WaterEntryTest extends TestCase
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

    public function test_adding_water_updates_daily_total(): void
    {
        $this->postJson('/api/water-entries', ['amount_ml' => 250])
            ->assertCreated()
            ->assertJsonPath('data.entry.amount_ml', 250)
            ->assertJsonPath('data.entry.log_date', '2026-12-03')
            ->assertJsonPath('data.water_ml', 250);

        $this->postJson('/api/water-entries', ['amount_ml' => 500])
            ->assertCreated()
            ->assertJsonPath('data.water_ml', 750);

        $this->assertDatabaseCount('water_entries', 2);
        $this->assertDatabaseHas('daily_logs', [
            'user_id' => $this->user->id,
            'log_date' => '2026-12-03',
            'water_ml' => 750,
        ]);
    }

    public function test_deleting_a_wrong_entry_recalculates_total(): void
    {
        $this->postJson('/api/water-entries', ['amount_ml' => 250]);
        $wrongId = $this->postJson('/api/water-entries', ['amount_ml' => 500])->json('data.entry.id');

        $this->deleteJson("/api/water-entries/{$wrongId}")
            ->assertOk()
            ->assertJsonPath('data.water_ml', 250);

        $this->assertDatabaseMissing('water_entries', ['id' => $wrongId]);
        $this->assertDatabaseHas('daily_logs', ['user_id' => $this->user->id, 'water_ml' => 250]);
    }

    public function test_cannot_delete_another_users_entry(): void
    {
        $othersEntry = WaterEntry::factory()->create();

        $this->deleteJson("/api/water-entries/{$othersEntry->id}")
            ->assertNotFound()
            ->assertJsonPath('message', 'Data tidak ditemukan.');

        $this->assertModelExists($othersEntry);
    }

    public function test_amount_must_be_realistic(): void
    {
        $this->postJson('/api/water-entries', ['amount_ml' => 10])
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['amount_ml' => 'Jumlah air harus antara 50 sampai 2000.']);
    }

    public function test_cannot_log_water_for_future_date(): void
    {
        $this->postJson('/api/water-entries', ['amount_ml' => 250, 'log_date' => '2026-12-05'])
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['log_date']);
    }
}
