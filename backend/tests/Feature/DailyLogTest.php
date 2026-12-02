<?php

namespace Tests\Feature;

use App\Models\DailyLog;
use App\Models\User;
use App\Models\WaterEntry;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use PHPUnit\Framework\Attributes\DataProvider;
use Tests\TestCase;

class DailyLogTest extends TestCase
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

    public function test_guest_cannot_access_daily_logs(): void
    {
        $this->app['auth']->forgetGuards();

        $this->getJson('/api/daily-logs')->assertUnauthorized();
    }

    public function test_put_creates_then_updates_a_single_log_per_date(): void
    {
        $this->putJson('/api/daily-logs/2026-12-03', ['steps' => 4200, 'mood' => 4])
            ->assertOk()
            ->assertJsonPath('data.log_date', '2026-12-03')
            ->assertJsonPath('data.steps', 4200)
            ->assertJsonPath('data.mood', 4);

        $this->putJson('/api/daily-logs/2026-12-03', ['weight_kg' => 62.5, 'health_score' => 71])
            ->assertOk()
            ->assertJsonPath('data.steps', 4200)
            ->assertJsonPath('data.weight_kg', 62.5);

        $this->assertDatabaseCount('daily_logs', 1);
        $this->assertDatabaseHas('daily_logs', [
            'user_id' => $this->user->id,
            'log_date' => '2026-12-03',
            'steps' => 4200,
            'mood' => 4,
            'health_score' => 71,
        ]);
    }

    public function test_sleep_duration_is_computed_across_midnight(): void
    {
        $this->putJson('/api/daily-logs/2026-12-03', ['bed_time' => '22:30', 'wake_time' => '05:15'])
            ->assertOk()
            ->assertJsonPath('data.sleep_minutes', 405)
            ->assertJsonPath('data.bed_time', '22:30')
            ->assertJsonPath('data.wake_time', '05:15');
    }

    public function test_show_returns_blank_log_with_water_entries_for_unlogged_date(): void
    {
        WaterEntry::factory()->for($this->user)->create(['log_date' => '2026-12-02', 'amount_ml' => 250]);

        $this->getJson('/api/daily-logs/2026-12-01')
            ->assertOk()
            ->assertJsonPath('data.id', null)
            ->assertJsonPath('data.steps', 0)
            ->assertJsonPath('data.water_entries', []);

        $this->getJson('/api/daily-logs/2026-12-02')
            ->assertOk()
            ->assertJsonCount(1, 'data.water_entries')
            ->assertJsonPath('data.water_entries.0.amount_ml', 250);
    }

    public function test_index_defaults_to_last_seven_days_of_own_logs(): void
    {
        foreach (['2026-11-26', '2026-11-27', '2026-12-03'] as $date) {
            DailyLog::factory()->for($this->user)->create(['log_date' => $date]);
        }
        DailyLog::factory()->create(['log_date' => '2026-12-03']); // milik user lain

        $this->getJson('/api/daily-logs')
            ->assertOk()
            ->assertJsonCount(2, 'data')
            ->assertJsonPath('data.0.log_date', '2026-12-03')
            ->assertJsonPath('data.1.log_date', '2026-11-27');
    }

    public function test_index_range_is_limited(): void
    {
        $this->getJson('/api/daily-logs?from=2026-01-01&to=2026-12-03')
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['from' => 'Rentang tanggal maksimal 92 hari.']);
    }

    /**
     * @param  array<string, mixed>  $payload
     */
    #[DataProvider('invalidLogs')]
    public function test_log_validation(array $payload, string $field, string $message): void
    {
        $this->putJson('/api/daily-logs/2026-12-03', $payload)
            ->assertUnprocessable()
            ->assertJsonValidationErrors([$field => $message]);
    }

    /**
     * @return array<string, array{array<string, mixed>, string, string}>
     */
    public static function invalidLogs(): array
    {
        return [
            'mood di luar 1-5' => [['mood' => 6], 'mood', 'Mood harus antara 1 sampai 5.'],
            'langkah negatif' => [['steps' => -5], 'steps', 'Langkah harus antara 0 sampai 100000.'],
            'jam tidur tanpa jam bangun' => [['bed_time' => '22:00'], 'wake_time', 'Jam bangun wajib diisi bila jam tidur diisi.'],
        ];
    }

    #[DataProvider('invalidDates')]
    public function test_invalid_or_future_dates_are_rejected(string $date, string $message): void
    {
        $this->putJson("/api/daily-logs/{$date}", ['steps' => 1])
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['date' => $message]);
    }

    /**
     * @return array<string, array{string, string}>
     */
    public static function invalidDates(): array
    {
        return [
            'tanggal tidak ada' => ['2026-02-30', 'Tanggal tidak valid.'],
            'format salah' => ['03-12-2026', 'Tanggal tidak valid.'],
            'masa depan' => ['2026-12-04', 'Tanggal tidak boleh di masa depan.'],
        ];
    }

    public function test_delete_removes_log_and_water_entries_of_that_date_only(): void
    {
        DailyLog::factory()->for($this->user)->create(['log_date' => '2026-12-02']);
        WaterEntry::factory()->for($this->user)->create(['log_date' => '2026-12-02']);
        $kept = DailyLog::factory()->for($this->user)->create(['log_date' => '2026-12-03']);
        $otherUsersLog = DailyLog::factory()->create(['log_date' => '2026-12-02']);

        $this->deleteJson('/api/daily-logs/2026-12-02')
            ->assertOk()
            ->assertJsonPath('message', 'Catatan dihapus.');

        $this->assertDatabaseMissing('daily_logs', ['user_id' => $this->user->id, 'log_date' => '2026-12-02']);
        $this->assertDatabaseCount('water_entries', 0);
        $this->assertModelExists($kept);
        $this->assertModelExists($otherUsersLog);
    }

    public function test_deleting_an_empty_date_returns_404(): void
    {
        $this->deleteJson('/api/daily-logs/2026-12-01')->assertNotFound();
    }
}
