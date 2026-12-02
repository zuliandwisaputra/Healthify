<?php

namespace Tests\Feature;

use App\Enums\MedicationStatus;
use App\Models\Medication;
use App\Models\MedicationLog;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class MedicationLogTest extends TestCase
{
    use RefreshDatabase;

    private User $user;

    protected function setUp(): void
    {
        parent::setUp();
        // Kamis (hari ISO 4), 3 Desember 2026 pukul 10.00 WIB.
        $this->travelTo(now()->setDate(2026, 12, 3)->setTime(10, 0));
        $this->user = User::factory()->create();
        Sanctum::actingAs($this->user);
    }

    public function test_todays_doses_are_generated_in_order_and_only_once(): void
    {
        Medication::factory()->for($this->user)->withTimes(['19:00', '07:00'])->create(['name' => 'Amlodipine', 'dosage' => '5 mg']);

        $this->getJson('/api/medication-logs/today')
            ->assertOk()
            ->assertJsonCount(2, 'data')
            ->assertJsonPath('data.0.medication_name', 'Amlodipine')
            ->assertJsonPath('data.0.dosage', '5 mg')
            ->assertJsonPath('data.0.scheduled_at', '2026-12-03T07:00:00+07:00')
            ->assertJsonPath('data.0.status', 'pending')
            ->assertJsonPath('data.1.scheduled_at', '2026-12-03T19:00:00+07:00');

        $this->getJson('/api/medication-logs/today')->assertJsonCount(2, 'data');
        $this->assertDatabaseCount('medication_logs', 2);
    }

    public function test_medications_not_scheduled_today_are_skipped(): void
    {
        Medication::factory()->for($this->user)->withTimes(['08:00'])->create(['days_of_week' => [1, 3, 5]]);
        Medication::factory()->for($this->user)->withTimes(['08:00'])->create(['is_active' => false]);
        Medication::factory()->for($this->user)->withTimes(['08:00'])->create(['end_date' => '2026-12-02']);
        Medication::factory()->for($this->user)->withTimes(['08:00'])->create(['start_date' => '2026-12-04']);

        $this->getJson('/api/medication-logs/today')
            ->assertOk()
            ->assertJsonCount(0, 'data');
    }

    public function test_user_marks_dose_as_taken_then_undoes_it(): void
    {
        Medication::factory()->for($this->user)->withTimes(['07:00'])->create();
        $logId = $this->getJson('/api/medication-logs/today')->json('data.0.id');

        $this->patchJson("/api/medication-logs/{$logId}", ['status' => 'taken'])
            ->assertOk()
            ->assertJsonPath('data.status', 'taken')
            ->assertJsonPath('data.taken_at', '2026-12-03T10:00:00+07:00')
            ->assertJsonPath('message', 'Ditandai sudah diminum.');

        $this->patchJson("/api/medication-logs/{$logId}", ['status' => 'pending'])
            ->assertOk()
            ->assertJsonPath('data.taken_at', null);

        $this->assertSame(MedicationStatus::Pending, MedicationLog::find($logId)->status);
    }

    public function test_user_can_skip_a_dose(): void
    {
        Medication::factory()->for($this->user)->withTimes(['07:00'])->create();
        $logId = $this->getJson('/api/medication-logs/today')->json('data.0.id');

        $this->patchJson("/api/medication-logs/{$logId}", ['status' => 'skipped'])
            ->assertOk()
            ->assertJsonPath('data.status', 'skipped')
            ->assertJsonPath('data.taken_at', null);
    }

    public function test_cannot_mark_another_users_dose(): void
    {
        $other = User::factory()->create();
        $medication = Medication::factory()->for($other)->withTimes(['07:00'])->create();
        $log = MedicationLog::query()->create([
            'medication_id' => $medication->id,
            'user_id' => $other->id,
            'scheduled_at' => '2026-12-03 07:00:00',
            'status' => MedicationStatus::Pending,
        ]);

        $this->patchJson("/api/medication-logs/{$log->id}", ['status' => 'taken'])->assertNotFound();

        $this->assertSame(MedicationStatus::Pending, $log->fresh()->status);
    }

    public function test_status_must_be_known(): void
    {
        Medication::factory()->for($this->user)->withTimes(['07:00'])->create();
        $logId = $this->getJson('/api/medication-logs/today')->json('data.0.id');

        $this->patchJson("/api/medication-logs/{$logId}", ['status' => 'missed'])
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['status']);
    }
}
