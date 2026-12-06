<?php

namespace Tests\Feature;

use App\Enums\MedicationStatus;
use App\Models\Medication;
use App\Models\MedicationLog;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use PHPUnit\Framework\Attributes\DataProvider;
use Tests\TestCase;

class MedicationTest extends TestCase
{
    use RefreshDatabase;

    private User $user;

    protected function setUp(): void
    {
        parent::setUp();
        // Kamis, 3 Desember 2026 pukul 10.00 WIB.
        $this->travelTo(now()->setDate(2026, 12, 3)->setTime(10, 0));
        $this->user = User::factory()->create();
        Sanctum::actingAs($this->user);
    }

    /**
     * @return array<string, mixed>
     */
    private function payload(array $overrides = []): array
    {
        return array_merge([
            'name' => 'Amlodipine',
            'dosage' => '5 mg',
            'notes' => 'Sesudah makan',
            'start_date' => '2026-12-01',
            'end_date' => null,
            'days_of_week' => [1, 2, 3, 4, 5, 6, 7],
            'times' => ['20:00', '08:00'],
        ], $overrides);
    }

    public function test_user_adds_medication_with_multiple_times(): void
    {
        $this->postJson('/api/medications', $this->payload())
            ->assertCreated()
            ->assertJsonPath('data.name', 'Amlodipine')
            ->assertJsonPath('data.times', ['08:00', '20:00'])
            ->assertJsonPath('data.days_of_week', [1, 2, 3, 4, 5, 6, 7])
            ->assertJsonPath('data.is_active', true);

        $medication = Medication::query()->sole();
        $this->assertSame($this->user->id, $medication->user_id);
        $this->assertDatabaseCount('medication_times', 2);
    }

    public function test_new_medication_only_schedules_doses_not_yet_passed_today(): void
    {
        $this->postJson('/api/medications', $this->payload())->assertCreated();

        // 08:00 sudah lewat saat obat ditambahkan pukul 10:00 → hanya dosis 20:00.
        $this->assertSame(
            ['2026-12-03 20:00:00'],
            MedicationLog::query()->pluck('scheduled_at')->map->format('Y-m-d H:i:s')->all(),
        );
    }

    public function test_listing_only_shows_own_medications(): void
    {
        Medication::factory()->for($this->user)->withTimes(['07:00'])->create(['name' => 'Vitamin D']);
        Medication::factory()->withTimes(['07:00'])->create(['name' => 'Obat Orang Lain']);

        $this->getJson('/api/medications')
            ->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.name', 'Vitamin D')
            ->assertJsonPath('data.0.times', ['07:00']);
    }

    public function test_update_replaces_times_and_reschedules_todays_pending_doses(): void
    {
        $medication = Medication::factory()->for($this->user)->withTimes(['07:00', '21:00'])->create();
        $this->getJson('/api/medication-logs/today')->assertJsonCount(2, 'data');
        MedicationLog::query()->where('scheduled_at', '2026-12-03 07:00:00')->update(['status' => MedicationStatus::Taken]);

        $this->putJson("/api/medications/{$medication->id}", $this->payload(['times' => ['07:00', '19:00']]))
            ->assertOk()
            ->assertJsonPath('data.times', ['07:00', '19:00']);

        $logs = MedicationLog::query()->orderBy('scheduled_at')->get();
        $this->assertSame(['07:00', '19:00'], $logs->map->scheduled_at->map->format('H:i')->all());
        $this->assertSame(MedicationStatus::Taken, $logs->first()->status, 'Dosis yang sudah diminum tidak boleh hilang.');
    }

    public function test_cannot_update_or_delete_another_users_medication(): void
    {
        $others = Medication::factory()->withTimes(['07:00'])->create(['name' => 'Milik Orang']);

        $this->putJson("/api/medications/{$others->id}", $this->payload())->assertNotFound();
        $this->deleteJson("/api/medications/{$others->id}")->assertNotFound();

        $this->assertSame('Milik Orang', $others->fresh()->name);
    }

    public function test_delete_removes_medication_with_times_and_logs(): void
    {
        $medication = Medication::factory()->for($this->user)->withTimes(['21:00'])->create();
        $this->getJson('/api/medication-logs/today');

        $this->deleteJson("/api/medications/{$medication->id}")
            ->assertOk()
            ->assertJsonPath('message', 'Obat dihapus.');

        $this->assertModelMissing($medication);
        $this->assertDatabaseCount('medication_times', 0);
        $this->assertDatabaseCount('medication_logs', 0);
    }

    /**
     * @param  array<string, mixed>  $overrides
     */
    #[DataProvider('invalidMedications')]
    public function test_medication_validation(array $overrides, string $field, string $message): void
    {
        $this->postJson('/api/medications', $this->payload($overrides))
            ->assertUnprocessable()
            ->assertJsonValidationErrors([$field => $message]);
    }

    /**
     * @return array<string, array{array<string, mixed>, string, string}>
     */
    public static function invalidMedications(): array
    {
        return [
            'tanpa nama' => [['name' => ''], 'name', 'Nama obat wajib diisi.'],
            'tanpa jam minum' => [['times' => []], 'times', 'Tambahkan minimal satu jam minum.'],
            'jam minum dobel' => [['times' => ['08:00', '08:00']], 'times.0', 'Jam minum tidak boleh sama.'],
            'tanpa hari' => [['days_of_week' => []], 'days_of_week', 'Pilih minimal satu hari.'],
            'selesai sebelum mulai' => [['end_date' => '2026-11-01'], 'end_date', 'Tanggal selesai harus sama dengan atau setelah tanggal mulai.'],
        ];
    }
}
