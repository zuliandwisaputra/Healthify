<?php

namespace App\Http\Requests;

use Illuminate\Contracts\Validation\ValidationRule;
use Illuminate\Foundation\Http\FormRequest;

/**
 * Validasi POST /api/circles/{id}/caregivers {caregiver_id, patient_id}.
 */
class StoreCaregiverRequest extends FormRequest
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
            'caregiver_id' => ['required', 'integer'],
            'patient_id' => ['required', 'integer', 'different:caregiver_id'],
        ];
    }

    /**
     * @return array<string, string>
     */
    public function messages(): array
    {
        return [
            'patient_id.different' => 'Pendamping dan yang didampingi harus orang yang berbeda.',
        ];
    }

    /**
     * @return array<string, string>
     */
    public function attributes(): array
    {
        return [
            'caregiver_id' => 'pendamping',
            'patient_id' => 'yang didampingi',
        ];
    }
}
