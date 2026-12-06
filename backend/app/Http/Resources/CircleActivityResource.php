<?php

namespace App\Http\Resources;

use App\Models\CircleActivity;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/**
 * Satu item feed circle.
 *
 * @mixin CircleActivity
 */
class CircleActivityResource extends JsonResource
{
    /**
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'circle_id' => $this->circle_id,
            'type' => $this->type->value,
            'user' => [
                'id' => $this->user_id,
                'name' => $this->user->name,
                'avatar_url' => $this->user->avatar_url,
            ],
            'message' => $this->message(),
            'note' => $this->payload['message'] ?? null,
            'payload' => $this->payload,
            'created_at' => $this->created_at->toIso8601String(),
        ];
    }
}
