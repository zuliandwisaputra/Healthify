<?php

namespace Tests\Feature;

use App\Contracts\PushGateway;
use App\Models\Circle;
use App\Models\FcmToken;
use App\Models\User;
use App\Services\Push\KreaitPushGateway;
use App\Services\Push\PushMessage;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Kreait\Firebase\Contract\Messaging;
use Kreait\Firebase\Exception\Messaging\NotFound;
use Kreait\Firebase\Exception\Messaging\ServerUnavailable;
use Kreait\Firebase\Messaging\Message;
use Kreait\Firebase\Messaging\MessageTarget;
use Kreait\Firebase\Messaging\MulticastSendReport;
use Kreait\Firebase\Messaging\SendReport;
use Laravel\Sanctum\Sanctum;
use Mockery;
use RuntimeException;
use Tests\TestCase;

/**
 * Pengiriman FCM HTTP v1 ke Firebase Installation ID (field "fid").
 */
class KreaitPushGatewayTest extends TestCase
{
    use RefreshDatabase;

    public function test_each_device_gets_a_fid_targeted_message_and_dead_fids_are_reported(): void
    {
        $unknown = MessageTarget::with(MessageTarget::UNKNOWN, 'unknown');
        $sent = [];

        $messaging = Mockery::mock(Messaging::class);
        $messaging->shouldReceive('sendAll')->once()->andReturnUsing(function (array $messages) use (&$sent, $unknown) {
            $sent = array_map(fn (Message $message) => $message->jsonSerialize(), $messages);

            return MulticastSendReport::withItems([
                SendReport::success($unknown, ['name' => 'projects/x/messages/1']),
                SendReport::failure($unknown, NotFound::becauseTokenNotFound('fid-uninstall')),
                SendReport::failure($unknown, new ServerUnavailable('FCM sedang sibuk')),
            ]);
        });

        $result = (new KreaitPushGateway($messaging))->send(
            ['fid-aktif', 'fid-uninstall', 'fid-sibuk'],
            new PushMessage('Waktunya minum obat pagi', 'Jadwal 07.00.', ['type' => 'medication_reminder', 'route' => '/medication'], 'healthify_reminders'),
        );

        $this->assertSame(['fid-aktif', 'fid-uninstall', 'fid-sibuk'], array_column($sent, 'fid'));
        $this->assertArrayNotHasKey('token', $sent[0]);
        $this->assertSame('Waktunya minum obat pagi', $sent[0]['notification']['title']);
        $this->assertSame('/medication', $sent[0]['data']['route']);
        $this->assertSame('healthify_reminders', $sent[0]['android']['notification']['channel_id']);
        $this->assertSame('high', $sent[0]['android']['priority']);

        $this->assertSame(1, $result->delivered);
        $this->assertSame(['fid-uninstall'], $result->deadTokens);
        $this->assertSame(['FCM sedang sibuk'], $result->errors);
    }

    public function test_missing_firebase_credentials_do_not_break_the_action_that_triggers_a_push(): void
    {
        // Seperti di laptop tanpa service account: klien Firebase gagal dibuat.
        $this->app->instance(PushGateway::class, new KreaitPushGateway(
            fn () => throw new RuntimeException('Unable to determine the Firebase Project ID'),
        ));
        $sender = User::factory()->create();
        $recipient = User::factory()->create();
        FcmToken::factory()->for($recipient)->create();
        $circle = Circle::factory()->for($sender, 'owner')->create();
        $circle->addMember($recipient);
        Sanctum::actingAs($sender);

        $this->postJson("/api/circles/{$circle->id}/nudges", ['to_user_id' => $recipient->id])->assertCreated();

        // Tetap masuk Kotak Notifikasi penerima walau push gagal.
        $this->assertDatabaseHas('app_notifications', ['user_id' => $recipient->id, 'type' => 'nudge']);
    }
}
