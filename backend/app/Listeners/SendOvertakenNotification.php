<?php

namespace App\Listeners;

use App\Enums\NotificationType;
use App\Events\ChallengeOvertaken;
use App\Services\PushNotifier;

/**
 * FCM N5: "Kamu disalip Raka!" untuk peserta yang turun peringkat; tap membuka
 * leaderboard. Maksimal sekali per jam per tantangan agar tidak berisik.
 */
class SendOvertakenNotification
{
    public function __construct(private PushNotifier $notifier) {}

    public function handle(ChallengeOvertaken $event): void
    {
        $challenge = $event->challenge;

        $recentlyNotified = $event->overtaken->appNotifications()
            ->where('type', NotificationType::ChallengeOvertaken->value)
            ->where('data->id', $challenge->id)
            ->where('created_at', '>=', now()->subMinutes(config('healthify.overtaken_cooldown_minutes')))
            ->exists();

        if ($recentlyNotified) {
            return;
        }

        $this->notifier->send(
            $event->overtaken,
            NotificationType::ChallengeOvertaken,
            "Kamu disalip {$event->overtaker->name}!",
            "Peringkatmu di \"{$challenge->title}\" turun ke #{$event->newRank}. Ayo kejar!",
            "/circle/challenge/{$challenge->id}",
            $challenge->id,
        );
    }
}
