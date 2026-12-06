<?php

namespace App\Http\Requests;

use Illuminate\Contracts\Validation\ValidationRule;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

/**
 * Validasi PUT /api/settings (target harian, jam bangun, Mode Puasa, privasi).
 */
class UpdateSettingsRequest extends FormRequest
{
    public const SHAREABLE_METRICS = ['score', 'steps', 'water', 'sleep', 'mood', 'medication'];

    public function authorize(): bool
    {
        return $this->user() !== null;
    }

    /**
     * @return array<string, ValidationRule|array<mixed>|string>
     */
    public function rules(): array
    {
        return [
            'step_goal' => ['sometimes', 'integer', 'between:1000,50000'],
            'water_goal_ml' => ['sometimes', 'integer', 'between:500,6000'],
            'sleep_goal_min' => ['sometimes', 'integer', 'between:240,720'],
            'wake_start' => ['sometimes', 'date_format:H:i'],
            'wake_end' => ['sometimes', 'date_format:H:i'],
            'fasting_enabled' => ['sometimes', 'boolean'],
            'sahur_time' => ['sometimes', 'nullable', 'date_format:H:i', 'required_if_accepted:fasting_enabled'],
            'iftar_time' => ['sometimes', 'nullable', 'date_format:H:i', 'required_if_accepted:fasting_enabled'],
            'share_metrics' => ['sometimes', 'array'],
            'share_metrics.*' => ['string', 'distinct', Rule::in(self::SHAREABLE_METRICS)],
        ];
    }

    /**
     * @return array<string, string>
     */
    public function attributes(): array
    {
        return [
            'step_goal' => 'target langkah',
            'water_goal_ml' => 'target air',
            'sleep_goal_min' => 'target tidur',
            'wake_start' => 'jam bangun',
            'wake_end' => 'jam tidur',
            'sahur_time' => 'jam sahur',
            'iftar_time' => 'jam berbuka',
            'share_metrics' => 'metrik yang dibagikan',
        ];
    }
}
