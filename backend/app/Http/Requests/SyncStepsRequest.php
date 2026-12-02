<?php

namespace App\Http\Requests;

use Illuminate\Contracts\Validation\ValidationRule;
use Illuminate\Foundation\Http\FormRequest;

/**
 * Validasi POST /api/steps/sync: tambahan langkah dari sensor sejak sinkron terakhir.
 */
class SyncStepsRequest extends FormRequest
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
            'steps_delta' => ['required', 'integer', 'between:1,30000'],
            'log_date' => ['sometimes', 'date_format:Y-m-d', 'before_or_equal:today'],
        ];
    }

    /**
     * @return array<string, string>
     */
    public function attributes(): array
    {
        return ['steps_delta' => 'tambahan langkah', 'log_date' => 'tanggal'];
    }
}
