<?php

namespace App\Http\Resources;

use App\Models\Circle;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/**
 * Ringkasan circle untuk daftar (GET /api/circles).
 *
 * @mixin Circle
 */
class CircleResource extends JsonResource
{
    /**
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        $viewerId = $request->user()?->id;

        return [
            'id' => $this->id,
            'name' => $this->name,
            'icon' => $this->icon,
            'invite_code' => $this->invite_code,
            'owner_id' => $this->owner_id,
            'is_owner' => $this->owner_id === $viewerId,
            'member_count' => $this->members->count(),
            // Maks. 5 anggota untuk deretan avatar.
            'members_preview' => $this->members->take(5)->map(fn ($member) => [
                'user_id' => $member->user_id,
                'name' => $member->user->name,
                'avatar_url' => $member->user->avatar_url,
            ])->values(),
        ];
    }
}
