<?php

namespace App\Http\Requests;

use Illuminate\Contracts\Validation\ValidationRule;
use Illuminate\Foundation\Http\FormRequest;

/**
 * Validasi POST /api/water-entries (tombol cepat 150/250/500 ml).
 */
class StoreWaterEntryRequest extends FormRequest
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
            'amount_ml' => ['required', 'integer', 'between:50,2000'],
            'log_date' => ['sometimes', 'date_format:Y-m-d', 'before_or_equal:today'],
        ];
    }

    /**
     * @return array<string, string>
     */
    public function attributes(): array
    {
        return ['amount_ml' => 'jumlah air', 'log_date' => 'tanggal'];
    }
}
