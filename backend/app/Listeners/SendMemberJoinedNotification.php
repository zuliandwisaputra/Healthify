<?php

namespace App\Listeners;

use App\Enums\NotificationType;
use App\Events\MemberJoined;
use App\Services\PushNotifier;

/**
 * FCM N6: anggota lain diberi tahu ada anggota baru; tap membuka Detail circle.
 */
class SendMemberJoinedNotification
{
    public function __construct(private PushNotifier $notifier) {}

    public function handle(MemberJoined $event): void
    {
        $circle = $event->circle;

        $this->notifier->send(
            $circle->otherMembers($event->member),
            NotificationType::MemberJoined,
            "Anggota baru di {$circle->name}",
            "{$event->member->name} bergabung. Yuk sapa dan saling semangati!",
            "/circle/{$circle->id}",
            $circle->id,
        );
    }
}
