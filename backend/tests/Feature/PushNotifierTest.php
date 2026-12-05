<?php

namespace Tests\Feature;

use App\Enums\NotificationType;
use App\Models\FcmToken;
use App\Models\User;
use App\Services\PushNotifier;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class PushNotifierTest extends TestCase
{
    use RefreshDatabase;

    public function test_notification_is_saved_to_inbox_and_sent_to_every_device(): void
    {
        $user = User::factory()->create();
        FcmToken::factory()->for($user)->create(['token' => 'hp-1']);
        FcmToken::factory()->for($user)->create(['token' => 'hp-2']);

        [$notification] = app(PushNotifier::class)->send(
            $user,
            NotificationType::Nudge,
            'Raka mencolekmu',
            'Ayo jalan pagi!',
            '/circle?select=7',
            7,
        );

        $this->assertDatabaseHas('app_notifications', [
            'id' => $notification->id,
            'user_id' => $user->id,
            'type' => 'nudge',
            'title' => 'Raka mencolekmu',
        ]);
        $this->assertCount(1, $this->push->sent);
        $this->assertSame(['hp-1', 'hp-2'], $this->push->sent[0]['tokens']);

        $message = $this->push->sent[0]['message'];
        $this->assertSame('Raka mencolekmu', $message->title);
        $this->assertSame([
            'type' => 'nudge',
            'route' => '/circle?select=7',
            'id' => '7',
            'notification_id' => (string) $notification->id,
        ], $message->data);
        $this->assertSame('healthify_circle', $message->androidChannel);
    }

    public function test_invalid_tokens_are_removed_automatically(): void
    {
        $user = User::factory()->create();
        FcmToken::factory()->for($user)->create(['token' => 'masih-aktif']);
        FcmToken::factory()->for($user)->create(['token' => 'sudah-uninstall']);
        $this->push->deadTokens = ['sudah-uninstall'];

        app(PushNotifier::class)->send($user, NotificationType::WaterReminder, 'Minum air', 'Yuk minum', '/log');

        $this->assertDatabaseHas('fcm_tokens', ['token' => 'masih-aktif']);
        $this->assertDatabaseMissing('fcm_tokens', ['token' => 'sudah-uninstall']);
    }

    public function test_user_without_device_still_gets_inbox_entry(): void
    {
        $user = User::factory()->create();

        app(PushNotifier::class)->send($user, NotificationType::MemberJoined, 'Anggota baru', 'Dinda bergabung', '/circle/3', 3);

        $this->assertSame(1, $user->appNotifications()->count());
        $this->assertSame([], $this->push->sent);
    }

    public function test_each_recipient_is_notified_once(): void
    {
        $users = User::factory()->count(2)->create();

        $saved = app(PushNotifier::class)->send(
            [$users[0], $users[1], $users[0]],
            NotificationType::ChallengeCreated,
            'Tantangan baru',
            'Ayo ikut',
            '/circle/challenge/5',
            5,
        );

        $this->assertCount(2, $saved);
    }

    public function test_check_fcm_command_sends_test_notification(): void
    {
        $user = User::factory()->create(['email' => 'sari@contoh.test']);
        FcmToken::factory()->for($user)->create(['token' => 'hp-sari', 'device_name' => 'SM A556E']);

        $this->artisan('healthify:check-fcm', ['email' => 'sari@contoh.test'])
            ->expectsOutputToContain('SM A556E')
            ->assertSuccessful();

        $this->assertSame('test', $user->appNotifications()->first()->type);
        $this->assertCount(1, $this->push->messagesTo('hp-sari'));
    }

    public function test_check_fcm_command_explains_missing_device(): void
    {
        User::factory()->create(['email' => 'baru@contoh.test']);

        $this->artisan('healthify:check-fcm', ['email' => 'baru@contoh.test'])
            ->expectsOutputToContain('belum punya HP terdaftar')
            ->assertFailed();
    }
}
