<?php

namespace Tests\Feature;

use App\Models\CaregiverLink;
use App\Models\Circle;
use App\Models\Medication;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class CaregiverTest extends TestCase
{
    use RefreshDatabase;

    private User $sari;

    private User $dinda;

    private User $raka;

    private Circle $circle;

    protected function setUp(): void
    {
        parent::setUp();
        $this->travelTo(now()->setDate(2026, 12, 3)->setTime(10, 0));
        $this->sari = User::factory()->create(['name' => 'Bu Sari']);
        $this->dinda = User::factory()->create(['name' => 'Dinda']);
        $this->raka = User::factory()->create(['name' => 'Raka']);
        // Dinda pemilik circle keluarga; Bu Sari & Raka anggota.
        $this->circle = Circle::factory()->for($this->dinda, 'owner')->create();
        $this->circle->addMember($this->sari);
        $this->circle->addMember($this->raka);
    }

    public function test_owner_assigns_caregiver_who_then_sees_patient_doses(): void
    {
        Medication::factory()->for($this->sari)->withTimes(['07:00', '19:00'])->create(['name' => 'Amlodipine']);

        Sanctum::actingAs($this->dinda);
        $this->postJson("/api/circles/{$this->circle->id}/caregivers", [
            'caregiver_id' => $this->dinda->id,
            'patient_id' => $this->sari->id,
        ])
            ->assertCreated()
            ->assertJsonPath('data.caregivers.0.caregiver_name', 'Dinda')
            ->assertJsonPath('data.caregivers.0.patient_name', 'Bu Sari');

        $this->getJson("/api/caregiver/patients/{$this->sari->id}/today")
            ->assertOk()
            ->assertJsonPath('data.patient.name', 'Bu Sari')
            ->assertJsonCount(2, 'data.doses')
            ->assertJsonPath('data.doses.0.medication_name', 'Amlodipine')
            ->assertJsonPath('data.doses.0.status', 'pending');
    }

    public function test_patient_can_choose_their_own_caregiver(): void
    {
        Sanctum::actingAs($this->sari);

        $this->postJson("/api/circles/{$this->circle->id}/caregivers", [
            'caregiver_id' => $this->raka->id,
            'patient_id' => $this->sari->id,
        ])->assertCreated();

        $this->assertDatabaseHas('caregiver_links', ['caregiver_id' => $this->raka->id, 'patient_id' => $this->sari->id]);
    }

    public function test_other_members_cannot_assign_caregivers_for_someone_else(): void
    {
        Sanctum::actingAs($this->raka);

        $this->postJson("/api/circles/{$this->circle->id}/caregivers", [
            'caregiver_id' => $this->raka->id,
            'patient_id' => $this->sari->id,
        ])
            ->assertForbidden()
            ->assertJsonPath('message', 'Hanya pemilik circle atau orang yang didampingi yang bisa menetapkan pendamping.');

        $this->assertDatabaseCount('caregiver_links', 0);
    }

    public function test_caregiver_and_patient_must_be_different_members(): void
    {
        $outsider = User::factory()->create();
        Sanctum::actingAs($this->dinda);

        $this->postJson("/api/circles/{$this->circle->id}/caregivers", [
            'caregiver_id' => $outsider->id,
            'patient_id' => $this->sari->id,
        ])->assertUnprocessable()->assertJsonValidationErrors(['caregiver_id']);

        $this->postJson("/api/circles/{$this->circle->id}/caregivers", [
            'caregiver_id' => $this->sari->id,
            'patient_id' => $this->sari->id,
        ])->assertUnprocessable()->assertJsonValidationErrors(['patient_id']);
    }

    public function test_only_caregivers_can_see_patient_doses(): void
    {
        Sanctum::actingAs($this->raka);

        $this->getJson("/api/caregiver/patients/{$this->sari->id}/today")->assertNotFound();
    }

    public function test_patient_can_revoke_caregiver_but_other_members_cannot(): void
    {
        $link = CaregiverLink::query()->create([
            'circle_id' => $this->circle->id,
            'caregiver_id' => $this->dinda->id,
            'patient_id' => $this->sari->id,
        ]);

        Sanctum::actingAs($this->raka);
        $this->deleteJson("/api/caregivers/{$link->id}")->assertForbidden();

        Sanctum::actingAs($this->sari);
        $this->deleteJson("/api/caregivers/{$link->id}")
            ->assertOk()
            ->assertJsonPath('message', 'Pendamping dicabut.');
        $this->assertModelMissing($link);
    }

    public function test_outsiders_cannot_touch_caregiver_links(): void
    {
        $link = CaregiverLink::query()->create([
            'circle_id' => $this->circle->id,
            'caregiver_id' => $this->dinda->id,
            'patient_id' => $this->sari->id,
        ]);
        Sanctum::actingAs(User::factory()->create());

        $this->deleteJson("/api/caregivers/{$link->id}")->assertNotFound();
        $this->postJson("/api/circles/{$this->circle->id}/caregivers", [
            'caregiver_id' => $this->dinda->id,
            'patient_id' => $this->sari->id,
        ])->assertNotFound();
    }
}
