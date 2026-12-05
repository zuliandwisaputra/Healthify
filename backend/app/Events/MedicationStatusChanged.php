<?php

namespace App\Events;

use App\Http\Resources\MedicationLogResource;
use App\Models\MedicationLog;
use Illuminate\Broadcasting\PrivateChannel;
use Illuminate\Contracts\Broadcasting\ShouldBroadcastNow;
use Illuminate\Contracts\Broadcasting\ShouldRescue;
use Illuminate\Contracts\Events\ShouldDispatchAfterCommit;
use Illuminate\Foundation\Events\Dispatchable;

/**
 * WebSocket (S12 Pantau Pendamping): status dosis berubah (diminum, dilewati,
 * dibatalkan, atau ditandai terlewat oleh scheduler) → dikirim ke channel
 * privat caregiver.{patientId} milik pendamping dan orangnya sendiri.
 */
class MedicationStatusChanged implements ShouldBroadcastNow, ShouldDispatchAfterCommit, ShouldRescue
{
    use Dispatchable;

    public function __construct(public MedicationLog $dose) {}

    public function broadcastOn(): PrivateChannel
    {
        return new PrivateChannel("caregiver.{$this->dose->user_id}");
    }

    public function broadcastAs(): string
    {
        return 'MedicationStatusChanged';
    }

    /**
     * Isi "dose" sama dengan satu dosis di GET /api/caregiver/patients/{id}/today.
     *
     * @return array{patient_id: int, dose: array<string, mixed>}
     */
    public function broadcastWith(): array
    {
        return [
            'patient_id' => $this->dose->user_id,
            'dose' => (new MedicationLogResource($this->dose->loadMissing('medication')))->resolve(),
        ];
    }
}
