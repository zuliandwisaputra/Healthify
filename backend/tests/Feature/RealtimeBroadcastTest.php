<?php

namespace Tests\Feature;

use App\Enums\ActivityType;
use App\Enums\MedicationStatus;
use App\Events\ActivityCreated;
use App\Events\LeaderboardUpdated;
use App\Events\MedicationStatusChanged;
use App\Events\MemberJoined;
use App\Events\NudgeSent;
use App\Models\CaregiverLink;
use App\Models\Challenge;
use App\Models\Circle;
use App\Models\Medication;
use App\Models\MedicationLog;
use App\Models\User;
use Illuminate\Broadcasting\BroadcastException;
use Illuminate\Broadcasting\BroadcastManager;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Event;
use Illuminate\Support\Facades\Exceptions;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

/**
 * WebSocket: event yang disiarkan ke Reverb untuk 3 layar realtime
 * (S7 Circle Feed, S9 Leaderboard, S12 Pantau Pendamping).
 */
class RealtimeBroadcastTest extends TestCase
{
    use RefreshDatabase;

    private User $sari;

    private User $dinda;

    private Circle $circle;

    protected function setUp(): void
    {
        parent::setUp();
        $this->travelTo(now()->setDate(2026, 12, 3)->setTime(10, 0));
        $this->sari = User::factory()->create(['name' => 'Bu Sari']);
        $this->dinda = User::factory()->create(['name' => 'Dinda']);
        $this->circle = Circle::factory()->for($this->dinda, 'owner')->create(['name' => 'Keluarga']);
        $this->circle->addMember($this->sari);
    }

    public function test_nudge_is_broadcast_to_the_circle_with_a_feed_item(): void
    {
        Event::fake([NudgeSent::class, ActivityCreated::class]);
        Sanctum::actingAs($this->dinda);

        $this->postJson("/api/circles/{$this->circle->id}/nudges", ['to_user_id' => $this->sari->id, 'message' => 'Ayo jalan pagi!'])
            ->assertCreated();

        Event::assertDispatched(NudgeSent::class, function (NudgeSent $event) {
            $this->assertSame("private-circle.{$this->circle->id}", $event->broadcastOn()->name);
            $this->assertSame('NudgeSent', $event->broadcastAs());
            $this->assertSame([
                'id' => $event->nudge->id,
                'circle_id' => $this->circle->id,
                'circle_name' => 'Keluarga',
                'from' => ['id' => $this->dinda->id, 'name' => 'Dinda'],
                'to_user_id' => $this->sari->id,
                'message' => 'Ayo jalan pagi!',
            ], $event->broadcastWith());

            return true;
        });
        Event::assertDispatched(ActivityCreated::class, function (ActivityCreated $event) {
            $payload = $event->broadcastWith();

            return $event->broadcastOn()->name === "private-circle.{$this->circle->id}"
                && $payload['type'] === ActivityType::Nudge->value
                && $payload['user']['name'] === 'Dinda'
                && $payload['message'] !== '';
        });
    }

    public function test_new_member_is_broadcast_to_the_circle(): void
    {
        Event::fake([MemberJoined::class, ActivityCreated::class]);
        $raka = User::factory()->create(['name' => 'Raka']);
        Sanctum::actingAs($raka);

        $this->postJson('/api/circles/join', ['invite_code' => $this->circle->invite_code])->assertCreated();

        Event::assertDispatched(MemberJoined::class, fn (MemberJoined $event) => $event->broadcastOn()->name === "private-circle.{$this->circle->id}"
            && $event->broadcastWith() === [
                'circle_id' => $this->circle->id,
                'member' => ['id' => $raka->id, 'name' => 'Raka', 'avatar_url' => null],
            ]);
        Event::assertDispatched(ActivityCreated::class, fn (ActivityCreated $event) => $event->activity->type === ActivityType::MemberJoined);
    }

    public function test_syncing_steps_broadcasts_the_new_leaderboard_only_when_totals_change(): void
    {
        $challenge = Challenge::factory()->for($this->circle)->create();
        $challenge->participants()->create(['user_id' => $this->sari->id]);
        $challenge->participants()->create(['user_id' => $this->dinda->id]);
        Event::fake([LeaderboardUpdated::class]);
        Sanctum::actingAs($this->sari);

        $this->postJson('/api/steps/sync', ['steps_delta' => 3200])->assertOk();

        Event::assertDispatchedTimes(LeaderboardUpdated::class, 1);
        Event::assertDispatched(LeaderboardUpdated::class, function (LeaderboardUpdated $event) use ($challenge) {
            $payload = $event->broadcastWith();
            $this->assertSame("private-challenge.{$challenge->id}", $event->broadcastOn()->name);
            $this->assertSame($challenge->id, $payload['challenge_id']);
            $this->assertSame(['Bu Sari', 'Dinda'], array_column($payload['entries'], 'name'));
            $this->assertSame([3200, 0], array_column($payload['entries'], 'total_progress'));
            // Satu siaran untuk semua HP: tidak ada baris "is_me".
            $this->assertSame([false, false], array_column($payload['entries'], 'is_me'));

            return true;
        });

        // Minum air mengubah catatan harian, tetapi total langkah tetap → tidak disiarkan lagi.
        $this->postJson('/api/water-entries', ['amount_ml' => 250])->assertCreated();
        Event::assertDispatchedTimes(LeaderboardUpdated::class, 1);
    }

    public function test_joining_or_leaving_a_challenge_updates_the_leaderboard(): void
    {
        $challenge = Challenge::factory()->for($this->circle)->create();
        Event::fake([LeaderboardUpdated::class]);
        Sanctum::actingAs($this->sari);

        $this->postJson("/api/challenges/{$challenge->id}/join")->assertOk();
        $this->postJson("/api/challenges/{$challenge->id}/join")->assertOk();
        Event::assertDispatchedTimes(LeaderboardUpdated::class, 1);

        $this->deleteJson("/api/challenges/{$challenge->id}/leave")->assertOk();
        Event::assertDispatchedTimes(LeaderboardUpdated::class, 2);
    }

    public function test_leaving_the_circle_removes_the_member_from_live_leaderboards(): void
    {
        $challenge = Challenge::factory()->for($this->circle)->create();
        $challenge->participants()->create(['user_id' => $this->sari->id]);
        Event::fake([LeaderboardUpdated::class]);
        Sanctum::actingAs($this->sari);

        $this->deleteJson("/api/circles/{$this->circle->id}/members/{$this->sari->id}")->assertOk();

        Event::assertDispatched(LeaderboardUpdated::class, fn (LeaderboardUpdated $event) => $event->challenge->is($challenge)
            && $event->broadcastWith()['entries'] === []);
    }

    public function test_marking_a_dose_is_broadcast_to_the_patients_caregivers(): void
    {
        Medication::factory()->for($this->sari)->withTimes(['07:00'])->create(['name' => 'Amlodipine']);
        Event::fake([MedicationStatusChanged::class]);
        Sanctum::actingAs($this->sari);
        $doseId = $this->getJson('/api/medication-logs/today')->json('data.0.id');

        $this->patchJson("/api/medication-logs/{$doseId}", ['status' => 'taken'])->assertOk();
        // Status sama dikirim ulang: tidak ada perubahan untuk disiarkan.
        $this->patchJson("/api/medication-logs/{$doseId}", ['status' => 'taken'])->assertOk();

        Event::assertDispatchedTimes(MedicationStatusChanged::class, 1);
        Event::assertDispatched(MedicationStatusChanged::class, function (MedicationStatusChanged $event) use ($doseId) {
            $payload = $event->broadcastWith();
            $this->assertSame("private-caregiver.{$this->sari->id}", $event->broadcastOn()->name);
            $this->assertSame('MedicationStatusChanged', $event->broadcastAs());
            $this->assertSame($this->sari->id, $payload['patient_id']);
            $this->assertSame($doseId, $payload['dose']['id']);
            $this->assertSame('Amlodipine', $payload['dose']['medication_name']);
            $this->assertSame('taken', $payload['dose']['status']);

            return true;
        });
    }

    public function test_scheduler_broadcasts_doses_it_marks_as_missed_today(): void
    {
        CaregiverLink::query()->create(['circle_id' => $this->circle->id, 'caregiver_id' => $this->dinda->id, 'patient_id' => $this->sari->id]);
        $medication = Medication::factory()->for($this->sari)->withTimes(['07:00', '19:00'])->create();
        // Sisa dosis kemarin ikut ditandai terlewat, tetapi tidak disiarkan.
        MedicationLog::query()->create([
            'medication_id' => $medication->id,
            'user_id' => $this->sari->id,
            'scheduled_at' => now()->subDay()->setTime(19, 0),
            'status' => MedicationStatus::Pending,
        ]);
        Event::fake([MedicationStatusChanged::class]);

        $this->artisan('healthify:flag-missed-doses')->assertSuccessful();

        Event::assertDispatchedTimes(MedicationStatusChanged::class, 1);
        Event::assertDispatched(MedicationStatusChanged::class, fn (MedicationStatusChanged $event) => $event->broadcastWith()['dose']['status'] === 'missed'
            && str_contains($event->broadcastWith()['dose']['scheduled_at'], 'T07:00'));
    }

    public function test_crud_still_succeeds_when_reverb_is_not_running(): void
    {
        // Reverb "mati": port tertutup → pengiriman gagal, tetapi hanya dilaporkan.
        config([
            'broadcasting.default' => 'reverb',
            'broadcasting.connections.reverb.key' => 'test-key',
            'broadcasting.connections.reverb.secret' => 'test-secret',
            'broadcasting.connections.reverb.app_id' => '1',
            'broadcasting.connections.reverb.options.host' => '127.0.0.1',
            'broadcasting.connections.reverb.options.port' => 1,
            'broadcasting.connections.reverb.options.scheme' => 'http',
            'broadcasting.connections.reverb.options.useTLS' => false,
        ]);
        $this->app->make(BroadcastManager::class)->forgetDrivers();
        Exceptions::fake();
        Medication::factory()->for($this->sari)->withTimes(['07:00'])->create();
        Sanctum::actingAs($this->sari);
        $doseId = $this->getJson('/api/medication-logs/today')->json('data.0.id');

        $this->patchJson("/api/medication-logs/{$doseId}", ['status' => 'taken'])
            ->assertOk()
            ->assertJsonPath('data.status', 'taken');

        $this->assertSame(MedicationStatus::Taken, MedicationLog::query()->find($doseId)->status);
        Exceptions::assertReported(BroadcastException::class);
    }
}
