<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

/**
 * Pengaturan user: target harian, jam bangun, Mode Puasa, metrik yang dibagikan.
 */
#[Fillable(['step_goal', 'water_goal_ml', 'sleep_goal_min', 'wake_start', 'wake_end', 'fasting_enabled', 'sahur_time', 'iftar_time', 'share_metrics'])]
class UserSetting extends Model
{
    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'step_goal' => 'integer',
            'water_goal_ml' => 'integer',
            'sleep_goal_min' => 'integer',
            'fasting_enabled' => 'boolean',
            'share_metrics' => 'array',
            'water_reminded_at' => 'immutable_datetime',
        ];
    }

    /**
     * Nilai default (PRD): sama dengan default kolom di migrasi.
     *
     * @var array<string, mixed>
     */
    protected $attributes = [
        'step_goal' => 8000,
        'water_goal_ml' => 2000,
        'sleep_goal_min' => 480,
        'wake_start' => '07:00:00',
        'wake_end' => '21:00:00',
        'fasting_enabled' => false,
        'share_metrics' => '["score","steps"]',
    ];

    /**
     * Metrik default yang dibagikan ke circle (PRD FR-4.5).
     */
    public const DEFAULT_SHARED = ['score', 'steps'];

    /**
     * Metrik yang dibagikan user ini ke anggota circle.
     *
     * @return list<string>
     */
    public function sharedMetrics(): array
    {
        return array_values($this->share_metrics ?? self::DEFAULT_SHARED);
    }

    /**
     * @return BelongsTo<User, $this>
     */
    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }
}
