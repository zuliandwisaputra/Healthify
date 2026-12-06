<?php

namespace Tests\Feature;

use App\Models\Circle;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class NudgeTest extends TestCase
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
        Sanctum::actingAs($this->raka);
    }

    public function test_member_nudges_another_member_and_it_appears_in_feed(): void
    {
        $this->postJson("/api/circles/{$this->circle->id}/nudges", [
            'to_user_id' => $this->sari->id,
            'message' => 'Ayo jalan pagi, Bu!',
        ])
            ->assertCreated()
            ->assertJsonPath('data.nudges_left', 2)
            ->assertJsonPath('message', 'Kamu mencolek Bu Sari.');

        $this->getJson("/api/circles/{$this->circle->id}/activities")
            ->assertJsonPath('data.items.0.type', 'nudge')
            ->assertJsonPath('data.items.0.message', 'Raka mencolek Bu Sari')
            ->assertJsonPath('data.items.0.note', 'Ayo jalan pagi, Bu!');

        $this->getJson("/api/circles/{$this->circle->id}")
            ->assertJsonPath('data.members.0.nudges_left', 2);
    }

    public function test_nudges_are_limited_to_three_per_person_per_day(): void
    {
        foreach ([2, 1, 0] as $left) {
            $this->postJson("/api/circles/{$this->circle->id}/nudges", ['to_user_id' => $this->sari->id])
                ->assertCreated()
                ->assertJsonPath('data.nudges_left', $left);
        }

        $this->postJson("/api/circles/{$this->circle->id}/nudges", ['to_user_id' => $this->sari->id])
            ->assertTooManyRequests()
            ->assertJsonPath('message', 'Kamu sudah mencolek Bu Sari 3 kali hari ini. Coba lagi besok.');
        $this->assertDatabaseCount('nudges', 3);

        $this->travel(1)->days();
        $this->postJson("/api/circles/{$this->circle->id}/nudges", ['to_user_id' => $this->sari->id])->assertCreated();
    }

    public function test_cannot_nudge_yourself_or_non_members(): void
    {
        $outsider = User::factory()->create();

        $this->postJson("/api/circles/{$this->circle->id}/nudges", ['to_user_id' => $this->raka->id])
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['to_user_id' => 'Kamu tidak bisa mencolek diri sendiri.']);
        $this->postJson("/api/circles/{$this->circle->id}/nudges", ['to_user_id' => $outsider->id])
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['to_user_id' => 'Anggota tidak ditemukan di circle ini.']);
    }

    public function test_outsiders_cannot_nudge_into_a_circle(): void
    {
        Sanctum::actingAs(User::factory()->create());

        $this->postJson("/api/circles/{$this->circle->id}/nudges", ['to_user_id' => $this->sari->id])->assertNotFound();
        $this->assertDatabaseCount('nudges', 0);
    }
}
