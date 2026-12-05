<?php

namespace Tests\Feature;

use App\Models\CaregiverLink;
use App\Models\Circle;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class DemoDataCommandTest extends TestCase
{
    use RefreshDatabase;

    public function test_it_seeds_seven_days_for_the_given_account(): void
    {
        $this->travelTo(now()->setDate(2026, 12, 3)->setTime(10, 0));
        $user = User::factory()->create(['email' => 'raka@example.com']);
        $other = User::factory()->create();

        $this->artisan('healthify:demo-data', ['email' => 'raka@example.com'])
            ->expectsOutputToContain('berhasil dibuat')
            ->assertSuccessful();

        $logs = $user->dailyLogs()->orderBy('log_date')->get();
        $this->assertCount(7, $logs);
        $this->assertSame('2026-11-26', $logs->first()->log_date->toDateString());
        $this->assertSame('2026-12-02', $logs->last()->log_date->toDateString());
        $this->assertTrue($logs->every(fn ($log) => $log->health_score !== null && $log->water_ml > 0));

        foreach ($logs as $log) {
            $this->assertSame($log->water_ml, (int) $user->waterEntries()->where('log_date', $log->log_date->toDateString())->sum('amount_ml'));
        }

        $this->assertSame(['Amlodipine', 'Vitamin D3'], $user->medications()->orderBy('name')->pluck('name')->all());
        $this->assertSame(21, $user->medicationLogs()->count(), '3 dosis per hari x 7 hari');
        $this->assertSame(0, $other->dailyLogs()->count());
    }

    public function test_running_twice_does_not_duplicate_data(): void
    {
        $user = User::factory()->create(['email' => 'raka@example.com']);

        $this->artisan('healthify:demo-data', ['email' => 'raka@example.com'])->assertSuccessful();
        $this->artisan('healthify:demo-data', ['email' => 'raka@example.com'])->assertSuccessful();

        $this->assertSame(7, $user->dailyLogs()->count());
        $this->assertSame(2, $user->medications()->count());
        $this->assertSame(21, $user->medicationLogs()->count());
    }

    public function test_unknown_email_fails_with_hint(): void
    {
        $this->artisan('healthify:demo-data', ['email' => 'belum-login@example.com'])
            ->expectsOutputToContain('Login dulu di aplikasi')
            ->assertFailed();
    }

    public function test_circle_option_seeds_demo_circle_with_challenge_and_feed(): void
    {
        $this->travelTo(now()->setDate(2026, 12, 3)->setTime(10, 0));
        $user = User::factory()->create(['email' => 'raka@example.com', 'name' => 'Zulian']);

        $this->artisan('healthify:demo-data', ['email' => 'raka@example.com', '--circle' => true])
            ->expectsOutputToContain('Keluarga Demo')
            ->assertSuccessful();
        // Dijalankan ulang tidak menggandakan circle, anggota, maupun feed.
        $this->artisan('healthify:demo-data', ['email' => 'raka@example.com', '--circle' => true])->assertSuccessful();

        $circle = Circle::query()->sole();
        $this->assertSame($user->id, $circle->owner_id);
        $this->assertSame(3, $circle->members()->count());
        $this->assertSame(10, $circle->activities()->count());
        $this->assertTrue(CaregiverLink::query()->where('caregiver_id', $user->id)->exists());

        $challenge = $circle->challenges()->sole();
        $this->assertSame('active', $challenge->status());
        $this->assertSame(3, $challenge->participants()->count());
        $this->assertTrue($challenge->participants()->get()->every(fn ($p) => $p->total_progress > 0));
    }
}
