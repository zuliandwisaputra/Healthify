<?php

namespace App\Events;

use App\Models\Circle;
use App\Models\User;
use Illuminate\Broadcasting\PrivateChannel;
use Illuminate\Contracts\Broadcasting\ShouldBroadcastNow;
use Illuminate\Contracts\Broadcasting\ShouldRescue;
use Illuminate\Contracts\Events\ShouldDispatchAfterCommit;
use Illuminate\Foundation\Events\Dispatchable;

/**
 * User baru bergabung ke circle lewat kode undangan.
 * - FCM N6: listener SendMemberJoinedNotification memberi tahu anggota lain.
 * - WebSocket: disiarkan ke channel privat circle.{id} agar daftar anggota
 *   di HP anggota lain langsung bertambah.
 */
class MemberJoined implements ShouldBroadcastNow, ShouldDispatchAfterCommit, ShouldRescue
{
    use Dispatchable;

    public function __construct(public Circle $circle, public User $member) {}

    public function broadcastOn(): PrivateChannel
    {
        return new PrivateChannel("circle.{$this->circle->id}");
    }

    public function broadcastAs(): string
    {
        return 'MemberJoined';
    }

    /**
     * @return array{circle_id: int, member: array{id: int, name: string, avatar_url: ?string}}
     */
    public function broadcastWith(): array
    {
        return [
            'circle_id' => $this->circle->id,
            'member' => [
                'id' => $this->member->id,
                'name' => $this->member->name,
                'avatar_url' => $this->member->avatar_url,
            ],
        ];
    }
}
