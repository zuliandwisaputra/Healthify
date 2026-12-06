<?php

namespace App\Http\Resources;

use App\Models\User;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/**
 * @mixin User
 */
class UserResource extends JsonResource
{
    /**
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'name' => $this->name,
            'email' => $this->email,
            'avatar_url' => $this->avatar_url,
            'birth_date' => $this->birth_date?->toDateString(),
            'gender' => $this->gender,
            'height_cm' => $this->height_cm,
            'profile_completed' => $this->hasCompletedProfile(),
        ];
    }
}
