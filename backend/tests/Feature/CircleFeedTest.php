<?php

namespace Tests\Feature;

use App\Enums\ActivityType;
use App\Models\Circle;
use App\Models\Medication;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class CircleFeedTest extends TestCase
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
        $this->circle = Circle::factory()->for($this->dinda, 'owner')->create();
        $this->circle->addMember($this->sari);
    }

    public function test_reaching_step_goal_is_posted_once_per_day_to_every_circle(): void
    {
        $otherCircle = Circle::factory()->create();
        $otherCircle->addMember($this->dinda);
        Sanctum::actingAs($this->dinda);

        $this->postJson('/api/steps/sync', ['steps_delta' => 7000])->assertOk();
        $this->assertSame(0, $this->activities(ActivityType::StepsGoal));

        $this->postJson('/api/steps/sync', ['steps_delta' => 1500])->assertOk();
        $this->postJson('/api/steps/sync', ['steps_delta' => 2000])->assertOk();

        $this->assertSame(1, $this->activities(ActivityType::StepsGoal));
        $this->assertSame(1, $otherCircle->activities()->where('type', ActivityType::StepsGoal)->count());

        $this->getJson("/api/circles/{$this->circle->id}/activities")
            ->assertOk()
            ->assertJsonPath('data.items.0.type', 'steps_goal')
            ->assertJsonPath('data.items.0.message', 'Dinda mencapai 8.000 langkah hari ini');
    }

    public function test_water_goal_is_posted_only_when_water_is_shared(): void
    {
        Sanctum::actingAs($this->dinda);

        $this->postJson('/api/water-entries', ['amount_ml' => 2000])->assertCreated();
        $this->assertSame(0, $this->activities(ActivityType::WaterGoal), 'air tidak dibagikan secara default');

        $this->putJson('/api/settings', ['share_metrics' => ['score', 'steps', 'water']])->assertOk();
        $this->travel(1)->days();
        $this->postJson('/api/water-entries', ['amount_ml' => 2000])->assertCreated();

        $this->assertSame(1, $this->activities(ActivityType::WaterGoal));
    }

    public function test_taking_medication_is_posted_without_medicine_name_when_shared(): void
    {
        Medication::factory()->for($this->sari)->withTimes(['07:00'])->create(['name' => 'Amlodipine']);
        Sanctum::actingAs($this->sari);
        $logId = $this->getJson('/api/medication-logs/today')->json('data.0.id');

        $this->patchJson("/api/medication-logs/{$logId}", ['status' => 'taken'])->assertOk();
        $this->assertSame(0, $this->activities(ActivityType::MedicationTaken), 'obat tidak dibagikan secara default');

        $this->putJson('/api/settings', ['share_metrics' => ['score', 'steps', 'medication']])->assertOk();
        $this->patchJson("/api/medication-logs/{$logId}", ['status' => 'pending'])->assertOk();
        $this->patchJson("/api/medication-logs/{$logId}", ['status' => 'taken'])->assertOk();

        $this->getJson("/api/circles/{$this->circle->id}/activities")
            ->assertJsonPath('data.items.0.message', 'Bu Sari sudah minum obat pagi');
    }

    public function test_feed_hides_activities_after_member_stops_sharing(): void
    {
        $this->sari->settingsOrDefault()->update(['share_metrics' => ['score', 'steps', 'water']]);
        Sanctum::actingAs($this->sari);
        $this->postJson('/api/water-entries', ['amount_ml' => 2000])->assertCreated();
        $this->assertSame(1, $this->activities(ActivityType::WaterGoal));

        $this->putJson('/api/settings', ['share_metrics' => ['score']])->assertOk();

        Sanctum::actingAs($this->dinda);
        $types = collect($this->getJson("/api/circles/{$this->circle->id}/activities")->json('data.items'))->pluck('type');
        $this->assertNotContains('water_goal', $types);
    }

    public function test_feed_is_paginated_newest_first(): void
    {
        foreach (range(1, 6) as $i) {
            $this->circle->activities()->create(['user_id' => $this->sari->id, 'type' => ActivityType::MemberJoined]);
        }
        Sanctum::actingAs($this->dinda);

        $page = $this->getJson("/api/circles/{$this->circle->id}/activities?limit=4")
            ->assertOk()
            ->assertJsonCount(4, 'data.items');
        $ids = collect($page->json('data.items'))->pluck('id');
        $this->assertSame($ids->sortDesc()->values()->all(), $ids->all());

        $this->getJson("/api/circles/{$this->circle->id}/activities?limit=4&before_id={$page->json('data.next_before_id')}")
            ->assertOk()
            ->assertJsonCount(2, 'data.items')
            ->assertJsonPath('data.next_before_id', null);
    }

    public function test_outsiders_cannot_read_the_feed(): void
    {
        Sanctum::actingAs(User::factory()->create());

        $this->getJson("/api/circles/{$this->circle->id}/activities")->assertNotFound();
    }

    private function activities(ActivityType $type): int
    {
        return $this->circle->activities()->where('type', $type)->count();
    }
}
