<?php

namespace App\Http\Resources;

use App\Models\DailyLog;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/**
 * Catatan harian. `id` null berarti tanggal itu belum pernah dicatat.
 *
 * @mixin DailyLog
 */
class DailyLogResource extends JsonResource
{
    /**
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'log_date' => $this->log_date->toDateString(),
            'steps' => $this->steps ?? 0,
            'water_ml' => $this->water_ml ?? 0,
            'sleep_minutes' => $this->sleep_minutes,
            'bed_time' => $this->bed_time === null ? null : substr($this->bed_time, 0, 5),
            'wake_time' => $this->wake_time === null ? null : substr($this->wake_time, 0, 5),
            'weight_kg' => $this->weight_kg === null ? null : (float) $this->weight_kg,
            'mood' => $this->mood,
            'energy' => $this->energy,
            'note' => $this->note,
            'health_score' => $this->health_score,
            'water_entries' => WaterEntryResource::collection($this->whenLoaded('waterEntries')),
            'updated_at' => $this->updated_at?->toIso8601String(),
        ];
    }
}
