<?php

namespace App\Http\Requests;

use Illuminate\Contracts\Validation\ValidationRule;
use Illuminate\Foundation\Http\FormRequest;

/**
 * Validasi POST /api/medications dan PUT /api/medications/{id}.
 */
class MedicationRequest extends FormRequest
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
            'name' => ['required', 'string', 'max:100'],
            'dosage' => ['nullable', 'string', 'max:100'],
            'notes' => ['nullable', 'string', 'max:500'],
            'start_date' => ['required', 'date_format:Y-m-d'],
            'end_date' => ['nullable', 'date_format:Y-m-d', 'after_or_equal:start_date'],
            'days_of_week' => ['required', 'array', 'min:1', 'max:7'],
            'days_of_week.*' => ['integer', 'between:1,7', 'distinct'],
            'times' => ['required', 'array', 'min:1', 'max:6'],
            'times.*' => ['date_format:H:i', 'distinct'],
            'is_active' => ['sometimes', 'boolean'],
        ];
    }

    /**
     * @return array<string, string>
     */
    public function messages(): array
    {
        return [
            'days_of_week.required' => 'Pilih minimal satu hari.',
            'times.required' => 'Tambahkan minimal satu jam minum.',
            'times.*.distinct' => 'Jam minum tidak boleh sama.',
        ];
    }

    /**
     * @return array<string, string>
     */
    public function attributes(): array
    {
        return [
            'name' => 'nama obat',
            'dosage' => 'dosis',
            'notes' => 'catatan',
            'start_date' => 'tanggal mulai',
            'end_date' => 'tanggal selesai',
            'days_of_week' => 'hari minum',
            'days_of_week.*' => 'hari minum',
            'times' => 'jam minum',
            'times.*' => 'jam minum',
        ];
    }
}
