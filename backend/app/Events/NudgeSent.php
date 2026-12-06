<?php

namespace App\Events;

use App\Models\Nudge;
use Illuminate\Broadcasting\PrivateChannel;
use Illuminate\Contracts\Broadcasting\ShouldBroadcastNow;
use Illuminate\Contracts\Broadcasting\ShouldRescue;
use Illuminate\Contracts\Events\ShouldDispatchAfterCommit;
use Illuminate\Foundation\Events\Dispatchable;

/**
 * Seorang anggota mencolek anggota lain.
 * - FCM N4: listener SendNudgeNotification mengirim push ke yang dicolek.
 * - WebSocket: disiarkan ke channel privat circle.{id}; HP yang dicolek
 *   menampilkan toast jika aplikasinya sedang terbuka (PRD FR-4.4).
 */
class NudgeSent implements ShouldBroadcastNow, ShouldDispatchAfterCommit, ShouldRescue
{
    use Dispatchable;

    public function __construct(public Nudge $nudge) {}

    public function broadcastOn(): PrivateChannel
    {
        return new PrivateChannel("circle.{$this->nudge->circle_id}");
    }

    public function broadcastAs(): string
    {
        return 'NudgeSent';
    }

    /**
     * @return array{id: int, circle_id: int, circle_name: string, from: array{id: int, name: string}, to_user_id: int, message: ?string}
     */
    public function broadcastWith(): array
    {
        $nudge = $this->nudge->loadMissing('sender', 'circle');

        return [
            'id' => $nudge->id,
            'circle_id' => $nudge->circle_id,
            'circle_name' => $nudge->circle->name,
            'from' => ['id' => $nudge->sender->id, 'name' => $nudge->sender->name],
            'to_user_id' => $nudge->to_user_id,
            'message' => $nudge->message,
        ];
    }
}
