<?php

namespace App\Http\Resources;

use App\Models\MedicationLog;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/**
 * Satu dosis terjadwal beserta info obatnya.
 *
 * @mixin MedicationLog
 */
class MedicationLogResource extends JsonResource
{
    /**
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'medication_id' => $this->medication_id,
            'medication_name' => $this->medication->name,
            'dosage' => $this->medication->dosage,
            'scheduled_at' => $this->scheduled_at->toIso8601String(),
            'status' => $this->status->value,
            'taken_at' => $this->taken_at?->toIso8601String(),
        ];
    }
}
