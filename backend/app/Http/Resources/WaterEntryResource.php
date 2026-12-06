<?php

namespace App\Http\Resources;

use App\Models\WaterEntry;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/**
 * Satu input minum air.
 *
 * @mixin WaterEntry
 */
class WaterEntryResource extends JsonResource
{
    /**
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'log_date' => $this->log_date->toDateString(),
            'amount_ml' => $this->amount_ml,
            'logged_at' => $this->logged_at->toIso8601String(),
        ];
    }
}
