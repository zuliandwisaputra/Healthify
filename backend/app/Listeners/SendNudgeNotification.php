<?php

namespace App\Listeners;

use App\Enums\NotificationType;
use App\Events\NudgeSent;
use App\Services\PushNotifier;

/**
 * FCM N4: yang dicolek menerima push notification; tap membuka tab Circle
 * dengan circle tersebut terpilih.
 */
class SendNudgeNotification
{
    public function __construct(private PushNotifier $notifier) {}

    public function handle(NudgeSent $event): void
    {
        $nudge = $event->nudge->loadMissing('sender', 'recipient', 'circle');

        $this->notifier->send(
            $nudge->recipient,
            NotificationType::Nudge,
            "{$nudge->sender->name} mencolekmu",
            $nudge->message ?? "Dari circle {$nudge->circle->name}. Ayo semangat jaga kesehatan hari ini!",
            "/circle?select={$nudge->circle_id}",
            $nudge->circle_id,
        );
    }
}
