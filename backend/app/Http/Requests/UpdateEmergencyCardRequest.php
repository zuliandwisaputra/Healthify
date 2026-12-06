<?php

namespace App\Http\Requests;

use Illuminate\Contracts\Validation\ValidationRule;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

/**
 * Validasi PUT /api/emergency-card (PRD FR-8.1: 1–3 kontak darurat).
 */
class UpdateEmergencyCardRequest extends FormRequest
{
    public const BLOOD_TYPES = ['A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-'];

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
            'blood_type' => ['nullable', Rule::in(self::BLOOD_TYPES)],
            'allergies' => ['nullable', 'string', 'max:1000'],
            'conditions' => ['nullable', 'string', 'max:1000'],
            'routine_meds' => ['nullable', 'string', 'max:1000'],
            'contacts' => ['required', 'array', 'min:1', 'max:3'],
            'contacts.*.name' => ['required', 'string', 'max:60'],
            'contacts.*.phone' => ['required', 'string', 'regex:/^\+?[0-9][0-9\s\-]{5,19}$/'],
            'contacts.*.relation' => ['nullable', 'string', 'max:30'],
        ];
    }

    /**
     * @return array<string, string>
     */
    public function messages(): array
    {
        return [
            'contacts.required' => 'Isi minimal satu kontak darurat.',
            'contacts.max' => 'Kontak darurat maksimal 3 orang.',
            'contacts.*.phone.regex' => 'Nomor telepon kontak tidak valid.',
        ];
    }

    /**
     * @return array<string, string>
     */
    public function attributes(): array
    {
        return [
            'blood_type' => 'golongan darah',
            'allergies' => 'alergi',
            'conditions' => 'kondisi penting',
            'routine_meds' => 'obat rutin',
            'contacts.*.name' => 'nama kontak',
            'contacts.*.phone' => 'nomor telepon',
            'contacts.*.relation' => 'hubungan',
        ];
    }
}
