<?php

namespace Tests\Feature;

use App\Models\Challenge;
use App\Models\Circle;
use App\Models\FcmToken;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

/**
 * FCM N4 (colek), N5 (disalip), N6 (anggota baru / tantangan baru).
 */
class CircleNotificationTest extends TestCase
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
        FcmToken::factory()->for($this->sari)->create(['token' => 'hp-sari']);
        FcmToken::factory()->for($this->raka)->create(['token' => 'hp-raka']);
        $this->circle = Circle::factory()->for($this->sari, 'owner')->create(['name' => 'Keluarga']);
        $this->circle->addMember($this->raka);
    }

    public function test_nudged_member_receives_push(): void
    {
        Sanctum::actingAs($this->raka);

        $this->postJson("/api/circles/{$this->circle->id}/nudges", [
            'to_user_id' => $this->sari->id,
            'message' => 'Ayo jalan pagi, Bu!',
        ])->assertCreated();

        $messages = $this->push->messagesTo('hp-sari');
        $this->assertCount(1, $messages);
        $this->assertSame('Raka mencolekmu', $messages[0]->title);
        $this->assertSame('Ayo jalan pagi, Bu!', $messages[0]->body);
        $this->assertSame("/circle?select={$this->circle->id}", $messages[0]->data['route']);
        $this->assertSame([], $this->push->messagesTo('hp-raka'));
    }

    public function test_nudge_without_message_uses_default_text(): void
    {
        Sanctum::actingAs($this->raka);

        $this->postJson("/api/circles/{$this->circle->id}/nudges", ['to_user_id' => $this->sari->id])->assertCreated();

        $this->assertSame(
            'Dari circle Keluarga. Ayo semangat jaga kesehatan hari ini!',
            $this->push->messagesTo('hp-sari')[0]->body,
        );
    }

    public function test_existing_members_are_told_about_a_new_member(): void
    {
        $dinda = User::factory()->create(['name' => 'Dinda']);
        FcmToken::factory()->for($dinda)->create(['token' => 'hp-dinda']);
        Sanctum::actingAs($dinda);

        $this->postJson('/api/circles/join', ['invite_code' => $this->circle->invite_code])->assertCreated();

        foreach (['hp-sari', 'hp-raka'] as $token) {
            $messages = $this->push->messagesTo($token);
            $this->assertCount(1, $messages);
            $this->assertSame('Anggota baru di Keluarga', $messages[0]->title);
            $this->assertSame('Dinda bergabung. Yuk sapa dan saling semangati!', $messages[0]->body);
            $this->assertSame("/circle/{$this->circle->id}", $messages[0]->data['route']);
        }
        $this->assertSame([], $this->push->messagesTo('hp-dinda'));
    }

    public function test_rejoining_does_not_notify_again(): void
    {
        Sanctum::actingAs($this->raka);

        $this->postJson('/api/circles/join', ['invite_code' => $this->circle->invite_code])->assertOk();

        $this->assertSame([], $this->push->sent);
    }

    public function test_other_members_are_invited_to_a_new_challenge(): void
    {
        Sanctum::actingAs($this->raka);

        $id = $this->postJson('/api/challenges', [
            'circle_id' => $this->circle->id,
            'title' => '7 hari 8.000 langkah',
            'metric' => 'steps',
            'daily_target' => 8000,
            'start_date' => '2026-12-03',
            'end_date' => '2026-12-09',
        ])->assertCreated()->json('data.id');

        $messages = $this->push->messagesTo('hp-sari');
        $this->assertCount(1, $messages);
        $this->assertSame('Tantangan baru di Keluarga', $messages[0]->title);
        $this->assertSame('Raka mengajak kamu ikut "7 hari 8.000 langkah".', $messages[0]->body);
        $this->assertSame("/circle/challenge/{$id}", $messages[0]->data['route']);
        $this->assertSame([], $this->push->messagesTo('hp-raka'));
    }

    public function test_participant_who_is_overtaken_gets_notified(): void
    {
        $challenge = $this->challengeWithBoth();
        $this->syncSteps($this->sari, 4000);

        $this->syncSteps($this->raka, 5000);

        $messages = $this->push->messagesTo('hp-sari');
        $this->assertCount(1, $messages);
        $this->assertSame('Kamu disalip Raka!', $messages[0]->title);
        $this->assertSame('Peringkatmu di "7 hari 8.000 langkah" turun ke #2. Ayo kejar!', $messages[0]->body);
        $this->assertSame("/circle/challenge/{$challenge->id}", $messages[0]->data['route']);
        $this->assertSame('challenge_overtaken', $messages[0]->data['type']);
    }

    public function test_catching_up_to_a_tie_or_passing_someone_at_zero_is_not_overtaking(): void
    {
        $this->challengeWithBoth();

        // Bu Sari masih 0: langkah pertama Raka tidak memberi tahu siapa pun.
        $this->syncSteps($this->raka, 3000);
        $this->assertSame([], $this->push->sent);

        // Bu Sari hanya menyamai Raka.
        $this->syncSteps($this->sari, 3000);
        $this->assertSame([], $this->push->messagesTo('hp-raka'));
    }

    public function test_overtaken_notifications_have_a_one_hour_cooldown(): void
    {
        $this->challengeWithBoth();
        $this->syncSteps($this->sari, 4000);
        $this->syncSteps($this->raka, 5000);
        $this->syncSteps($this->sari, 2000);
        $this->syncSteps($this->raka, 2000);

        $this->assertCount(1, $this->push->messagesTo('hp-sari'));
        $this->assertCount(1, $this->push->messagesTo('hp-raka'));

        $this->travel(61)->minutes();
        $this->syncSteps($this->sari, 2000);

        $this->assertCount(2, $this->push->messagesTo('hp-raka'));
    }

    public function test_finished_challenges_do_not_send_overtaken_notifications(): void
    {
        Challenge::factory()->for($this->circle)->create([
            'start_date' => '2026-11-20',
            'end_date' => '2026-11-26',
        ])->participants()->createMany([
            ['user_id' => $this->sari->id, 'total_progress' => 4000],
            ['user_id' => $this->raka->id, 'total_progress' => 0],
        ]);
        Sanctum::actingAs($this->raka);

        $this->putJson('/api/daily-logs/2026-11-25', ['steps' => 9000])->assertOk();

        $this->assertSame([], $this->push->sent);
    }

    private function challengeWithBoth(): Challenge
    {
        $challenge = Challenge::factory()->for($this->circle)->create(['title' => '7 hari 8.000 langkah']);
        $challenge->participants()->createMany([
            ['user_id' => $this->sari->id, 'total_progress' => 0],
            ['user_id' => $this->raka->id, 'total_progress' => 0],
        ]);

        return $challenge;
    }

    private function syncSteps(User $user, int $delta): void
    {
        Sanctum::actingAs($user);
        $this->postJson('/api/steps/sync', ['steps_delta' => $delta])->assertOk();
    }
}
