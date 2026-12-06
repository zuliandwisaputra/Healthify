<?php

namespace App\Events;

use App\Http\Resources\CircleActivityResource;
use App\Models\CircleActivity;
use Illuminate\Broadcasting\PrivateChannel;
use Illuminate\Contracts\Broadcasting\ShouldBroadcastNow;
use Illuminate\Contracts\Broadcasting\ShouldRescue;
use Illuminate\Contracts\Events\ShouldDispatchAfterCommit;
use Illuminate\Foundation\Events\Dispatchable;

/**
 * WebSocket (S7 Circle Feed): aktivitas baru di feed langsung muncul di HP
 * anggota lain lewat channel privat circle.{id}.
 *
 * ShouldBroadcastNow = dikirim langsung tanpa queue worker; ShouldRescue =
 * jika Reverb mati, error hanya dicatat di log dan CRUD tetap berhasil.
 */
class ActivityCreated implements ShouldBroadcastNow, ShouldDispatchAfterCommit, ShouldRescue
{
    use Dispatchable;

    public function __construct(public CircleActivity $activity) {}

    public function broadcastOn(): PrivateChannel
    {
        return new PrivateChannel("circle.{$this->activity->circle_id}");
    }

    public function broadcastAs(): string
    {
        return 'ActivityCreated';
    }

    /**
     * Isi sama dengan satu item GET /api/circles/{id}/activities.
     *
     * @return array<string, mixed>
     */
    public function broadcastWith(): array
    {
        return (new CircleActivityResource($this->activity->loadMissing('user')))->resolve();
    }
}
