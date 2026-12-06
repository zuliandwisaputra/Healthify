<?php

namespace App\Http\Requests;

use Illuminate\Contracts\Validation\ValidationRule;
use Illuminate\Foundation\Http\FormRequest;

/**
 * Validasi PUT /api/daily-logs/{date}: buat atau ubah catatan harian.
 * Jumlah air tidak diubah di sini (dihitung dari water_entries).
 */
class UpsertDailyLogRequest extends FormRequest
{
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
            'steps' => ['sometimes', 'integer', 'between:0,100000'],
            'sleep_minutes' => ['sometimes', 'nullable', 'integer', 'between:0,1440'],
            // Tanpa 'sometimes' agar required_with tetap diperiksa saat salah satunya kosong.
            'bed_time' => ['nullable', 'date_format:H:i', 'required_with:wake_time'],
            'wake_time' => ['nullable', 'date_format:H:i', 'required_with:bed_time'],
            'weight_kg' => ['sometimes', 'nullable', 'numeric', 'between:20,300'],
            'mood' => ['sometimes', 'nullable', 'integer', 'between:1,5'],
            'energy' => ['sometimes', 'nullable', 'integer', 'between:1,5'],
            'note' => ['sometimes', 'nullable', 'string', 'max:500'],
            'health_score' => ['sometimes', 'nullable', 'integer', 'between:0,100'],
        ];
    }

    /**
     * @return array<string, string>
     */
    public function attributes(): array
    {
        return [
            'steps' => 'langkah',
            'sleep_minutes' => 'durasi tidur',
            'bed_time' => 'jam tidur',
            'wake_time' => 'jam bangun',
            'weight_kg' => 'berat badan',
            'mood' => 'mood',
            'energy' => 'energi',
            'note' => 'catatan',
            'health_score' => 'skor sehat',
        ];
    }
}
