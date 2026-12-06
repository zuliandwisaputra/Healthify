<?php

namespace App\Http\Resources;

use App\Models\Medication;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/**
 * Obat beserta jam minum dan hari aktif.
 *
 * @mixin Medication
 */
class MedicationResource extends JsonResource
{
    /**
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'name' => $this->name,
            'dosage' => $this->dosage,
            'notes' => $this->notes,
            'start_date' => $this->start_date->toDateString(),
            'end_date' => $this->end_date?->toDateString(),
            'days_of_week' => array_values($this->days_of_week ?? []),
            'times' => $this->times->map(fn ($time) => substr($time->time, 0, 5))->values(),
            'is_active' => $this->is_active,
        ];
    }
}
