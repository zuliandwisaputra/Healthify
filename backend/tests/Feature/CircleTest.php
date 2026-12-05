<?php

namespace Tests\Feature;

use App\Models\CaregiverLink;
use App\Models\Challenge;
use App\Models\Circle;
use App\Models\DailyLog;
use App\Models\User;
use App\Services\InviteCode;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class CircleTest extends TestCase
{
    use RefreshDatabase;

    private User $sari;

    private User $dinda;

    protected function setUp(): void
    {
        parent::setUp();
        $this->travelTo(now()->setDate(2026, 12, 3)->setTime(10, 0));
        $this->sari = User::factory()->create(['name' => 'Bu Sari']);
        $this->dinda = User::factory()->create(['name' => 'Dinda']);
    }

    public function test_two_accounts_join_the_same_circle(): void
    {
        Sanctum::actingAs($this->sari);
        $code = $this->postJson('/api/circles', ['name' => 'Keluarga', 'icon' => 'family'])
            ->assertCreated()
            ->assertJsonPath('data.name', 'Keluarga')
            ->assertJsonPath('data.my_role', 'owner')
            ->assertJsonPath('data.member_count', 1)
            ->json('data.invite_code');

        $this->assertMatchesRegularExpression('/^['.InviteCode::ALPHABET.']{6}$/', $code);

        // Kode boleh diketik huruf kecil dengan spasi/tanda hubung.
        Sanctum::actingAs($this->dinda);
        $typed = strtolower(substr($code, 0, 3).'-'.substr($code, 3));
        $this->postJson('/api/circles/join', ['invite_code' => " {$typed} "])
            ->assertCreated()
            ->assertJsonPath('data.my_role', 'member')
            ->assertJsonPath('data.member_count', 2)
            ->assertJsonPath('data.members.0.name', 'Bu Sari')
            ->assertJsonPath('data.members.1.name', 'Dinda')
            ->assertJsonPath('data.members.1.is_me', true);

        $this->getJson('/api/circles')
            ->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.member_count', 2)
            ->assertJsonPath('data.0.is_owner', false);

        $circle = Circle::query()->sole();
        $this->assertSame(['circle_created', 'member_joined'], $circle->activities()->orderBy('id')->pluck('type')->map->value->all());
    }

    public function test_joining_twice_does_not_duplicate_membership(): void
    {
        $circle = Circle::factory()->for($this->sari, 'owner')->create();
        Sanctum::actingAs($this->dinda);

        $this->postJson('/api/circles/join', ['invite_code' => $circle->invite_code])->assertCreated();
        $this->postJson('/api/circles/join', ['invite_code' => $circle->invite_code])
            ->assertOk()
            ->assertJsonPath('message', 'Kamu sudah menjadi anggota circle ini.');

        $this->assertSame(2, $circle->members()->count());
    }

    public function test_wrong_invite_code_is_rejected(): void
    {
        Sanctum::actingAs($this->dinda);

        $this->postJson('/api/circles/join', ['invite_code' => 'ZZZZZZ'])
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['invite_code' => 'Kode undangan tidak ditemukan.']);

        $this->postJson('/api/circles/join', ['invite_code' => 'ABC'])
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['invite_code' => 'Kode undangan terdiri dari 6 karakter.']);
    }

    public function test_guessing_invite_codes_is_rate_limited(): void
    {
        Sanctum::actingAs($this->dinda);

        for ($i = 0; $i < 10; $i++) {
            $this->postJson('/api/circles/join', ['invite_code' => 'ZZZZZZ'])->assertUnprocessable();
        }

        $this->postJson('/api/circles/join', ['invite_code' => 'ZZZZZZ'])->assertTooManyRequests();
    }

    public function test_circle_creation_is_validated(): void
    {
        Sanctum::actingAs($this->sari);

        $this->postJson('/api/circles', ['name' => '', 'icon' => 'rocket'])
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['name', 'icon']);
    }

    public function test_members_only_see_metrics_each_member_shares(): void
    {
        $circle = Circle::factory()->for($this->sari, 'owner')->create();
        $circle->addMember($this->dinda);
        $this->dinda->settingsOrDefault()->update(['share_metrics' => ['score', 'steps', 'water']]);
        DailyLog::factory()->for($this->sari)->create(['log_date' => '2026-12-03', 'steps' => 4200, 'water_ml' => 900, 'health_score' => 61]);
        DailyLog::factory()->for($this->dinda)->create(['log_date' => '2026-12-03', 'steps' => 9100, 'water_ml' => 1500]);

        Sanctum::actingAs($this->dinda);
        $this->getJson("/api/circles/{$circle->id}")
            ->assertOk()
            // Bu Sari memakai privasi default: skor & langkah saja.
            ->assertJsonPath('data.members.0.shared', ['score', 'steps'])
            ->assertJsonPath('data.members.0.today.score', 61)
            ->assertJsonPath('data.members.0.today.steps', 4200)
            ->assertJsonPath('data.members.0.today.water_ml', null)
            ->assertJsonPath('data.members.0.today.medication', null)
            ->assertJsonPath('data.members.0.nudges_left', 3)
            ->assertJsonPath('data.members.1.today.water_ml', 1500)
            ->assertJsonPath('data.members.1.nudges_left', null);
    }

    public function test_non_members_cannot_see_or_change_a_circle(): void
    {
        $circle = Circle::factory()->for($this->sari, 'owner')->create();
        Sanctum::actingAs($this->dinda);

        $this->getJson("/api/circles/{$circle->id}")->assertNotFound();
        $this->putJson("/api/circles/{$circle->id}", ['name' => 'Ambil alih'])->assertNotFound();
        $this->deleteJson("/api/circles/{$circle->id}")->assertNotFound();
        $this->getJson('/api/circles')->assertOk()->assertJsonCount(0, 'data');
    }

    public function test_owner_renames_circle_and_regenerates_code(): void
    {
        $circle = Circle::factory()->for($this->sari, 'owner')->create();
        $oldCode = $circle->invite_code;
        Sanctum::actingAs($this->sari);

        $this->putJson("/api/circles/{$circle->id}", ['name' => 'Keluarga Besar', 'regenerate_code' => true])
            ->assertOk()
            ->assertJsonPath('data.name', 'Keluarga Besar');

        $this->assertNotSame($oldCode, $circle->fresh()->invite_code);
    }

    public function test_members_cannot_rename_or_delete_a_circle(): void
    {
        $circle = Circle::factory()->for($this->sari, 'owner')->create();
        $circle->addMember($this->dinda);
        Sanctum::actingAs($this->dinda);

        $this->putJson("/api/circles/{$circle->id}", ['name' => 'Punya Dinda'])
            ->assertForbidden()
            ->assertJsonPath('message', 'Hanya pemilik circle yang bisa mengubah circle.');
        $this->deleteJson("/api/circles/{$circle->id}")->assertForbidden();

        $this->assertModelExists($circle);
    }

    public function test_owner_removes_member_with_their_caregiver_role_and_challenges(): void
    {
        $circle = Circle::factory()->for($this->sari, 'owner')->create();
        $circle->addMember($this->dinda);
        $link = $circle->caregiverLinks()->create(['caregiver_id' => $this->dinda->id, 'patient_id' => $this->sari->id]);
        $challenge = Challenge::factory()->for($circle)->create();
        $challenge->participants()->create(['user_id' => $this->dinda->id]);

        Sanctum::actingAs($this->sari);
        $this->deleteJson("/api/circles/{$circle->id}/members/{$this->dinda->id}")
            ->assertOk()
            ->assertJsonPath('message', 'Dinda dikeluarkan dari circle.');

        $this->assertFalse($circle->hasMember($this->dinda));
        $this->assertModelMissing($link);
        $this->assertDatabaseMissing('challenge_participants', ['user_id' => $this->dinda->id]);
    }

    public function test_member_can_leave_but_owner_cannot(): void
    {
        $circle = Circle::factory()->for($this->sari, 'owner')->create();
        $circle->addMember($this->dinda);

        Sanctum::actingAs($this->sari);
        $this->deleteJson("/api/circles/{$circle->id}/members/{$this->sari->id}")
            ->assertForbidden()
            ->assertJsonPath('message', 'Pemilik tidak bisa keluar dari circle. Hapus circle jika sudah tidak dipakai.');

        Sanctum::actingAs($this->dinda);
        $this->deleteJson("/api/circles/{$circle->id}/members/{$this->dinda->id}")
            ->assertOk()
            ->assertJsonPath('message', 'Kamu keluar dari circle.');
        $this->assertFalse($circle->hasMember($this->dinda));
    }

    public function test_members_cannot_remove_other_members(): void
    {
        $raka = User::factory()->create();
        $circle = Circle::factory()->for($this->sari, 'owner')->create();
        $circle->addMember($this->dinda);
        $circle->addMember($raka);

        Sanctum::actingAs($this->dinda);
        $this->deleteJson("/api/circles/{$circle->id}/members/{$raka->id}")->assertForbidden();

        $this->assertTrue($circle->hasMember($raka));
    }

    public function test_owner_deletes_circle_with_its_data(): void
    {
        $circle = Circle::factory()->for($this->sari, 'owner')->create();
        $circle->addMember($this->dinda);
        $link = CaregiverLink::query()->create(['circle_id' => $circle->id, 'caregiver_id' => $this->dinda->id, 'patient_id' => $this->sari->id]);
        Challenge::factory()->for($circle)->create();

        Sanctum::actingAs($this->sari);
        $this->deleteJson("/api/circles/{$circle->id}")->assertOk();

        $this->assertModelMissing($circle);
        $this->assertModelMissing($link);
        $this->assertDatabaseCount('circle_members', 0);
        $this->assertDatabaseCount('challenges', 0);
        $this->assertDatabaseCount('circle_activities', 0);
    }
}
