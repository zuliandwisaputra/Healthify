<?php

namespace App\Http\Requests;

use App\Models\Circle;
use Illuminate\Contracts\Validation\ValidationRule;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

/**
 * Validasi POST /api/circles dan PUT /api/circles/{id}.
 */
class CircleRequest extends FormRequest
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
        $required = $this->isMethod('POST') ? 'required' : 'sometimes';

        return [
            'name' => [$required, 'string', 'min:2', 'max:40'],
            'icon' => ['nullable', 'string', Rule::in(Circle::ICONS)],
            // Hanya saat ubah: buat kode undangan baru (mis. kode lama tersebar).
            'regenerate_code' => ['sometimes', 'boolean'],
        ];
    }

    /**
     * @return array<string, string>
     */
    public function attributes(): array
    {
        return [
            'name' => 'nama circle',
            'icon' => 'ikon',
        ];
    }
}
