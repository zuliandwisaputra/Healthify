<?php

namespace App\Listeners;

use App\Enums\NotificationType;
use App\Events\ChallengeCreated;
use App\Services\PushNotifier;

/**
 * FCM N6: anggota circle lain diajak ikut tantangan baru; tap membuka Tantangan.
 */
class SendChallengeCreatedNotification
{
    public function __construct(private PushNotifier $notifier) {}

    public function handle(ChallengeCreated $event): void
    {
        $challenge = $event->challenge->loadMissing('circle', 'creator');

        $this->notifier->send(
            $challenge->circle->otherMembers($challenge->creator),
            NotificationType::ChallengeCreated,
            "Tantangan baru di {$challenge->circle->name}",
            "{$challenge->creator->name} mengajak kamu ikut \"{$challenge->title}\".",
            "/circle/challenge/{$challenge->id}",
            $challenge->id,
        );
    }
}
