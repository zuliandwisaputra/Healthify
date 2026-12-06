<?php

namespace App\Http\Resources;

use App\Models\UserSetting;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/**
 * Pengaturan user (target harian, jam bangun, Mode Puasa, privasi).
 *
 * @mixin UserSetting
 */
class UserSettingResource extends JsonResource
{
    /**
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        return [
            'step_goal' => $this->step_goal,
            'water_goal_ml' => $this->water_goal_ml,
            'sleep_goal_min' => $this->sleep_goal_min,
            'wake_start' => $this->wake_start === null ? null : substr($this->wake_start, 0, 5),
            'wake_end' => $this->wake_end === null ? null : substr($this->wake_end, 0, 5),
            'fasting_enabled' => $this->fasting_enabled,
            'sahur_time' => $this->sahur_time === null ? null : substr($this->sahur_time, 0, 5),
            'iftar_time' => $this->iftar_time === null ? null : substr($this->iftar_time, 0, 5),
            'share_metrics' => $this->share_metrics ?? ['score', 'steps'],
        ];
    }
}
