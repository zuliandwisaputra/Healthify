<?php

namespace App\Http\Resources;

use App\Models\EmergencyCard;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/**
 * Kartu Darurat (hanya untuk pemiliknya).
 *
 * @mixin EmergencyCard
 */
class EmergencyCardResource extends JsonResource
{
    /**
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        return [
            'blood_type' => $this->blood_type,
            'allergies' => $this->allergies,
            'conditions' => $this->conditions,
            'routine_meds' => $this->routine_meds,
            'contacts' => array_values($this->contacts ?? []),
            'updated_at' => $this->updated_at?->toIso8601String(),
        ];
    }
}
