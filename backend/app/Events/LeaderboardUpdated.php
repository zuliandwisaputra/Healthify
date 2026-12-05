<?php

namespace App\Events;

use App\Models\Challenge;
use App\Services\ChallengeProgress;
use Illuminate\Broadcasting\PrivateChannel;
use Illuminate\Contracts\Broadcasting\ShouldBroadcastNow;
use Illuminate\Contracts\Broadcasting\ShouldRescue;
use Illuminate\Contracts\Events\ShouldDispatchAfterCommit;
use Illuminate\Foundation\Events\Dispatchable;

/**
 * WebSocket (S9 Leaderboard): urutan terbaru dikirim ke channel privat
 * challenge.{id} setiap progres peserta berubah atau ada yang ikut/keluar.
 */
class LeaderboardUpdated implements ShouldBroadcastNow, ShouldDispatchAfterCommit, ShouldRescue
{
    use Dispatchable;

    public function __construct(public Challenge $challenge) {}

    public function broadcastOn(): PrivateChannel
    {
        return new PrivateChannel("challenge.{$this->challenge->id}");
    }

    public function broadcastAs(): string
    {
        return 'LeaderboardUpdated';
    }

    /**
     * Leaderboard dihitung saat dikirim (setelah commit) agar selalu terbaru.
     * "is_me" selalu false: tiap HP menandai barisnya sendiri dari user_id.
     *
     * @return array{challenge_id: int, entries: list<array<string, mixed>>}
     */
    public function broadcastWith(): array
    {
        return [
            'challenge_id' => $this->challenge->id,
            'entries' => app(ChallengeProgress::class)->leaderboard($this->challenge),
        ];
    }
}
