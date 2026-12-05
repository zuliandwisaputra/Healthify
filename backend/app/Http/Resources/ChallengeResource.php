<?php

namespace App\Http\Resources;

use App\Models\Challenge;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/**
 * Tantangan beserta status untuk user yang melihat (ikut/tidak, progresnya).
 *
 * @mixin Challenge
 */
class ChallengeResource extends JsonResource
{
    /**
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        $viewer = $request->user();
        $mine = $this->participants->firstWhere('user_id', $viewer->id);
        $status = $this->status();

        return [
            'id' => $this->id,
            'circle_id' => $this->circle_id,
            'circle_name' => $this->circle->name,
            'creator_id' => $this->creator_id,
            'creator_name' => $this->creator->name,
            'title' => $this->title,
            'metric' => $this->metric->value,
            'daily_target' => $this->daily_target,
            'start_date' => $this->start_date->toDateString(),
            'end_date' => $this->end_date->toDateString(),
            'duration_days' => $this->durationDays(),
            'current_day' => $this->currentDay(),
            'status' => $status,
            'participant_count' => $this->participants->count(),
            'joined' => $mine !== null,
            'my_progress' => $mine?->total_progress,
            'can_edit' => $this->creator_id === $viewer->id && $status === 'upcoming',
            'can_delete' => $this->creator_id === $viewer->id || $this->circle->owner_id === $viewer->id,
        ];
    }
}
