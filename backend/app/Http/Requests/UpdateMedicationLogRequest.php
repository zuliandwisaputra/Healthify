<?php

namespace App\Http\Requests;

use App\Enums\MedicationStatus;
use Illuminate\Contracts\Validation\ValidationRule;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

/**
 * Validasi PATCH /api/medication-logs/{id}: tandai diminum / dilewati / batalkan.
 */
class UpdateMedicationLogRequest extends FormRequest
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
            'status' => ['required', Rule::in([
                MedicationStatus::Taken->value,
                MedicationStatus::Skipped->value,
                MedicationStatus::Pending->value,
            ])],
        ];
    }
}
