<?php

namespace App\Http\Requests;

use Illuminate\Contracts\Validation\ValidationRule;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

/**
 * Validasi PUT /api/me (ubah profil & data dasar onboarding).
 */
class UpdateProfileRequest extends FormRequest
{
    /**
     * User hanya bisa mengubah profilnya sendiri (route tanpa ID).
     */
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
            'name' => ['sometimes', 'required', 'string', 'max:100'],
            'birth_date' => ['sometimes', 'nullable', 'date', 'before:today', 'after:1900-01-01'],
            'gender' => ['sometimes', 'nullable', Rule::in(['male', 'female'])],
            'height_cm' => ['sometimes', 'nullable', 'integer', 'between:50,250'],
        ];
    }

    /**
     * @return array<string, string>
     */
    public function messages(): array
    {
        return [
            'birth_date.before' => 'Tanggal lahir harus sebelum hari ini.',
        ];
    }

    /**
     * @return array<string, string>
     */
    public function attributes(): array
    {
        return [
            'name' => 'nama',
            'birth_date' => 'tanggal lahir',
            'gender' => 'jenis kelamin',
            'height_cm' => 'tinggi badan',
        ];
    }
}
