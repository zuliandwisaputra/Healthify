<?php

namespace Tests\Feature;

use App\Models\DailyLog;
use App\Models\FcmToken;
use App\Models\User;
use App\Models\WaterEntry;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

/**
 * FCM N3: pengingat minum air tiap 2 jam di jam bangun / Mode Puasa.
 */
class WaterReminderTest extends TestCase
{
    use RefreshDatabase;

    private User $user;

    protected function setUp(): void
    {
        parent::setUp();
        $this->travelTo(now()->setDate(2026, 12, 3)->setTime(6, 30));
        $this->user = User::factory()->create();
        FcmToken::factory()->for($this->user)->create(['token' => 'hp-user']);
    }

    public function test_reminders_follow_wake_hours_every_two_hours(): void
    {
        $sentAt = [];
        foreach (['06:30', '07:00', '07:01', '08:59', '09:00', '20:59', '21:00', '22:00'] as $time) {
            [$hour, $minute] = explode(':', $time);
            $this->travelTo(now()->setTime((int) $hour, (int) $minute));
            $before = count($this->push->sent);
            $this->artisan('healthify:remind-water')->assertSuccessful();
            if (count($this->push->sent) > $before) {
                $sentAt[] = $time;
            }
        }

        // 07.00–21.00 (default): 07.00, 09.00, ..., 21.00.
        $this->assertSame(['07:00', '09:00', '21:00'], $sentAt);
        $message = $this->push->messagesTo('hp-user')[0];
        $this->assertSame('Sudah minum air?', $message->title);
        $this->assertSame('Hari ini baru 0 dari 2.000 ml. Yuk minum segelas sekarang.', $message->body);
        $this->assertSame('/log', $message->data['route']);
    }

    public function test_reminder_is_skipped_when_target_is_reached(): void
    {
        DailyLog::factory()->for($this->user)->create(['log_date' => '2026-12-03', 'water_ml' => 2000]);
        $this->travelTo(now()->setTime(11, 0));

        $this->artisan('healthify:remind-water')->assertSuccessful();

        $this->assertSame([], $this->push->sent);
    }

    public function test_progress_is_shown_when_partly_done(): void
    {
        DailyLog::factory()->for($this->user)->create(['log_date' => '2026-12-03', 'water_ml' => 750]);
        $this->travelTo(now()->setTime(11, 0));

        $this->artisan('healthify:remind-water')->assertSuccessful();

        $this->assertSame('Hari ini baru 750 dari 2.000 ml. Yuk minum segelas sekarang.', $this->push->messagesTo('hp-user')[0]->body);
    }

    public function test_late_slot_is_not_sent_when_scheduler_was_off(): void
    {
        $this->travelTo(now()->setTime(9, 40));

        $this->artisan('healthify:remind-water')->assertSuccessful();

        $this->assertSame([], $this->push->sent);
    }

    public function test_custom_wake_hours_are_used(): void
    {
        $this->user->settingsOrDefault()->update(['wake_start' => '05:30', 'wake_end' => '22:00']);
        $this->travelTo(now()->setTime(5, 30));

        $this->artisan('healthify:remind-water')->assertSuccessful();

        $this->assertCount(1, $this->push->sent);
    }

    public function test_fasting_mode_moves_reminders_between_iftar_and_sahur(): void
    {
        $this->user->settingsOrDefault()->update([
            'fasting_enabled' => true,
            'sahur_time' => '04:30',
            'iftar_time' => '18:00',
        ]);

        $sentAt = [];
        foreach (['2026-12-03 07:00', '2026-12-03 13:00', '2026-12-03 18:00', '2026-12-04 02:00', '2026-12-04 04:00', '2026-12-04 06:00'] as $moment) {
            $this->travelTo(now()->parse($moment));
            $before = count($this->push->sent);
            $this->artisan('healthify:remind-water')->assertSuccessful();
            if (count($this->push->sent) > $before) {
                $sentAt[] = $moment;
            }
        }

        $this->assertSame(['2026-12-03 18:00', '2026-12-04 02:00', '2026-12-04 04:00'], $sentAt);
        $message = $this->push->messagesTo('hp-user')[0];
        $this->assertSame('Cicil minum air sebelum sahur', $message->title);
        $this->assertSame('Sejak berbuka baru 0 dari 2.000 ml. Yuk minum segelas sekarang.', $message->body);
    }

    public function test_fasting_mode_counts_water_since_iftar(): void
    {
        $this->user->settingsOrDefault()->update([
            'fasting_enabled' => true,
            'sahur_time' => '04:30',
            'iftar_time' => '18:00',
        ]);
        // Minum sebelum berbuka (sahur tadi pagi) tidak dihitung.
        WaterEntry::factory()->for($this->user)->create(['amount_ml' => 500, 'logged_at' => now()->setTime(4, 0)]);
        WaterEntry::factory()->for($this->user)->create(['amount_ml' => 1500, 'logged_at' => now()->setTime(18, 30)]);
        WaterEntry::factory()->for($this->user)->create(['amount_ml' => 500, 'logged_at' => now()->setTime(19, 30)]);

        $this->travelTo(now()->setTime(20, 0));
        $this->artisan('healthify:remind-water')->assertSuccessful();

        $this->assertSame([], $this->push->sent);
    }

    public function test_users_without_a_device_are_skipped(): void
    {
        $this->user->fcmTokens()->delete();
        $this->travelTo(now()->setTime(9, 0));

        $this->artisan('healthify:remind-water')->assertSuccessful();

        $this->assertSame(0, $this->user->appNotifications()->count());
    }
}
