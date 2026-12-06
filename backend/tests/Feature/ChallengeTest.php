<?php

namespace Tests\Feature;

use App\Models\Challenge;
use App\Models\Circle;
use App\Models\DailyLog;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class ChallengeTest extends TestCase
{
    use RefreshDatabase;

    private User $sari;

    private User $raka;

    private Circle $circle;

    protected function setUp(): void
    {
        parent::setUp();
        $this->travelTo(now()->setDate(2026, 12, 3)->setTime(10, 0));
        $this->sari = User::factory()->create(['name' => 'Bu Sari']);
        $this->raka = User::factory()->create(['name' => 'Raka']);
        $this->circle = Circle::factory()->for($this->sari, 'owner')->create();
        $this->circle->addMember($this->raka);
    }

    public function test_member_creates_challenge_and_joins_it_automatically(): void
    {
        Sanctum::actingAs($this->raka);

        $this->postJson('/api/challenges', $this->payload())
            ->assertCreated()
            ->assertJsonPath('data.title', '7 hari 8.000 langkah')
            ->assertJsonPath('data.status', 'active')
            ->assertJsonPath('data.duration_days', 7)
            ->assertJsonPath('data.current_day', 1)
            ->assertJsonPath('data.joined', true)
            ->assertJsonPath('data.participant_count', 1)
            ->assertJsonPath('data.can_edit', false);

        $this->getJson("/api/circles/{$this->circle->id}/activities")
            ->assertJsonPath('data.items.0.message', 'Raka membuat tantangan "7 hari 8.000 langkah"');
    }

    public function test_challenge_rules_are_validated(): void
    {
        Sanctum::actingAs($this->raka);

        $this->postJson('/api/challenges', $this->payload(['end_date' => '2026-12-04']))
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['end_date' => 'Durasi tantangan harus 3–30 hari.']);
        $this->postJson('/api/challenges', $this->payload(['end_date' => '2027-01-02']))
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['end_date']);
        $this->postJson('/api/challenges', $this->payload(['daily_target' => 200]))
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['daily_target' => 'Target harian harus antara 1.000–50.000 langkah.']);
        $this->postJson('/api/challenges', $this->payload(['start_date' => '2026-12-02']))
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['start_date' => 'Tanggal mulai paling cepat hari ini.']);
        $this->postJson('/api/challenges', $this->payload(['metric' => 'sleep']))
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['metric']);

        $this->assertDatabaseCount('challenges', 0);
    }

    public function test_outsiders_cannot_create_or_see_challenges(): void
    {
        $challenge = Challenge::factory()->for($this->circle)->create();
        Sanctum::actingAs(User::factory()->create());

        $this->postJson('/api/challenges', $this->payload())->assertNotFound();
        $this->getJson("/api/circles/{$this->circle->id}/challenges")->assertNotFound();
        $this->getJson("/api/challenges/{$challenge->id}/leaderboard")->assertNotFound();
        $this->postJson("/api/challenges/{$challenge->id}/join")->assertNotFound();
    }

    public function test_leaderboard_sums_daily_progress_since_start(): void
    {
        $challenge = Challenge::factory()->for($this->circle)->create([
            'start_date' => '2026-12-01',
            'end_date' => '2026-12-07',
        ]);
        $challenge->participants()->create(['user_id' => $this->sari->id]);
        DailyLog::factory()->for($this->raka)->create(['log_date' => '2026-11-30', 'steps' => 20000]);
        DailyLog::factory()->for($this->raka)->create(['log_date' => '2026-12-01', 'steps' => 9000]);
        DailyLog::factory()->for($this->raka)->create(['log_date' => '2026-12-02', 'steps' => 5000]);
        DailyLog::factory()->for($this->sari)->create(['log_date' => '2026-12-02', 'steps' => 8000]);

        // Bergabung belakangan: langkah sejak tanggal mulai tetap dihitung.
        Sanctum::actingAs($this->raka);
        $this->postJson("/api/challenges/{$challenge->id}/join")
            ->assertOk()
            ->assertJsonPath('data.joined', true)
            ->assertJsonPath('data.my_progress', 14000);

        $this->getJson("/api/challenges/{$challenge->id}/leaderboard")
            ->assertOk()
            ->assertJsonPath('data.challenge.current_day', 3)
            ->assertJsonPath('data.entries.0.name', 'Raka')
            ->assertJsonPath('data.entries.0.rank', 1)
            ->assertJsonPath('data.entries.0.total_progress', 14000)
            ->assertJsonPath('data.entries.0.days_met', 1)
            ->assertJsonPath('data.entries.0.is_me', true)
            ->assertJsonPath('data.entries.1.name', 'Bu Sari')
            ->assertJsonPath('data.entries.1.rank', 2)
            ->assertJsonPath('data.entries.1.days_met', 1);

        $this->getJson("/api/circles/{$this->circle->id}/activities")
            ->assertJsonPath('data.items.0.message', 'Raka ikut tantangan "7 hari 8.000 langkah"');
    }

    public function test_syncing_steps_moves_the_leaderboard(): void
    {
        $challenge = Challenge::factory()->for($this->circle)->create();
        $challenge->participants()->create(['user_id' => $this->sari->id, 'total_progress' => 0]);
        $challenge->participants()->create(['user_id' => $this->raka->id, 'total_progress' => 0]);

        Sanctum::actingAs($this->raka);
        $this->postJson('/api/steps/sync', ['steps_delta' => 3000])->assertOk();
        Sanctum::actingAs($this->sari);
        $this->postJson('/api/steps/sync', ['steps_delta' => 4500])->assertOk();

        $this->getJson("/api/challenges/{$challenge->id}/leaderboard")
            ->assertJsonPath('data.entries.0.name', 'Bu Sari')
            ->assertJsonPath('data.entries.0.total_progress', 4500)
            ->assertJsonPath('data.entries.1.total_progress', 3000);

        // Catatan hari ini dihapus → progres ikut turun.
        $this->deleteJson('/api/daily-logs/2026-12-03')->assertOk();
        $this->getJson("/api/challenges/{$challenge->id}/leaderboard")
            ->assertJsonPath('data.entries.0.name', 'Raka')
            ->assertJsonPath('data.entries.1.total_progress', 0);
    }

    public function test_water_challenge_counts_water_entries(): void
    {
        $challenge = Challenge::factory()->for($this->circle)->create(['metric' => 'water', 'daily_target' => 2000, 'title' => 'Minum 2 liter']);
        $challenge->participants()->create(['user_id' => $this->raka->id]);
        Sanctum::actingAs($this->raka);

        $this->postJson('/api/water-entries', ['amount_ml' => 500])->assertCreated();
        $entryId = $this->postJson('/api/water-entries', ['amount_ml' => 250])->json('data.entry.id');
        $this->deleteJson("/api/water-entries/{$entryId}")->assertOk();

        $this->getJson("/api/challenges/{$challenge->id}/leaderboard")
            ->assertJsonPath('data.entries.0.total_progress', 500);
    }

    public function test_tied_participants_share_a_rank(): void
    {
        $challenge = Challenge::factory()->for($this->circle)->create();
        $challenge->participants()->create(['user_id' => $this->sari->id, 'total_progress' => 5000]);
        $challenge->participants()->create(['user_id' => $this->raka->id, 'total_progress' => 5000]);
        Sanctum::actingAs($this->raka);

        $this->getJson("/api/challenges/{$challenge->id}/leaderboard")
            ->assertJsonPath('data.entries.0.rank', 1)
            ->assertJsonPath('data.entries.1.rank', 1);
    }

    public function test_creator_edits_only_before_start(): void
    {
        $upcoming = Challenge::factory()->for($this->circle)->create([
            'creator_id' => $this->raka->id,
            'start_date' => '2026-12-05',
            'end_date' => '2026-12-11',
        ]);
        $started = Challenge::factory()->for($this->circle)->create(['creator_id' => $this->raka->id]);
        Sanctum::actingAs($this->raka);

        $this->putJson("/api/challenges/{$upcoming->id}", $this->payload([
            'title' => 'Jalan 10 ribu',
            'daily_target' => 10000,
            'start_date' => '2026-12-05',
            'end_date' => '2026-12-09',
        ], withCircle: false))
            ->assertOk()
            ->assertJsonPath('data.title', 'Jalan 10 ribu')
            ->assertJsonPath('data.duration_days', 5)
            ->assertJsonPath('data.can_edit', true);

        $this->putJson("/api/challenges/{$started->id}", $this->payload(withCircle: false))
            ->assertForbidden()
            ->assertJsonPath('message', 'Tantangan yang sudah dimulai tidak bisa diubah.');
    }

    public function test_only_creator_can_edit(): void
    {
        $challenge = Challenge::factory()->for($this->circle)->create([
            'creator_id' => $this->sari->id,
            'start_date' => '2026-12-05',
            'end_date' => '2026-12-11',
        ]);
        Sanctum::actingAs($this->raka);

        $this->putJson("/api/challenges/{$challenge->id}", $this->payload(withCircle: false))
            ->assertForbidden()
            ->assertJsonPath('message', 'Hanya pembuat tantangan yang bisa mengubahnya.');
    }

    public function test_creator_or_circle_owner_can_delete(): void
    {
        $byRaka = Challenge::factory()->for($this->circle)->create(['creator_id' => $this->raka->id]);
        $bySari = Challenge::factory()->for($this->circle)->create(['creator_id' => $this->sari->id]);

        Sanctum::actingAs($this->raka);
        $this->deleteJson("/api/challenges/{$bySari->id}")->assertForbidden();

        // Bu Sari pemilik circle: boleh menghapus tantangan buatan Raka.
        Sanctum::actingAs($this->sari);
        $this->deleteJson("/api/challenges/{$byRaka->id}")->assertOk();
        $this->assertModelMissing($byRaka);
        $this->assertModelExists($bySari);
    }

    public function test_cannot_join_finished_challenge_but_can_leave(): void
    {
        $finished = Challenge::factory()->for($this->circle)->create(['start_date' => '2026-11-20', 'end_date' => '2026-11-26']);
        $active = Challenge::factory()->for($this->circle)->create();
        $active->participants()->create(['user_id' => $this->raka->id]);
        Sanctum::actingAs($this->raka);

        $this->postJson("/api/challenges/{$finished->id}/join")
            ->assertUnprocessable()
            ->assertJsonPath('message', 'Tantangan ini sudah selesai.');

        $this->deleteJson("/api/challenges/{$active->id}/leave")
            ->assertOk()
            ->assertJsonPath('data.joined', false);
    }

    public function test_circle_challenges_list_active_first(): void
    {
        Challenge::factory()->for($this->circle)->create(['title' => 'Selesai', 'start_date' => '2026-11-20', 'end_date' => '2026-11-26']);
        Challenge::factory()->for($this->circle)->create(['title' => 'Akan datang', 'start_date' => '2026-12-10', 'end_date' => '2026-12-16']);
        Challenge::factory()->for($this->circle)->create(['title' => 'Berjalan']);
        Sanctum::actingAs($this->raka);

        $this->getJson("/api/circles/{$this->circle->id}/challenges")
            ->assertOk()
            ->assertJsonPath('data.0.title', 'Berjalan')
            ->assertJsonPath('data.1.title', 'Akan datang')
            ->assertJsonPath('data.1.status', 'upcoming')
            ->assertJsonPath('data.1.current_day', 0)
            ->assertJsonPath('data.2.status', 'finished');
    }

    /**
     * @param  array<string, mixed>  $overrides
     * @return array<string, mixed>
     */
    private function payload(array $overrides = [], bool $withCircle = true): array
    {
        return array_merge(array_filter([
            'circle_id' => $withCircle ? $this->circle->id : null,
            'title' => '7 hari 8.000 langkah',
            'metric' => 'steps',
            'daily_target' => 8000,
            'start_date' => '2026-12-03',
            'end_date' => '2026-12-09',
        ]), $overrides);
    }
}
