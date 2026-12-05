<?php

namespace App\Http\Requests;

use App\Services\InviteCode;
use Illuminate\Contracts\Validation\ValidationRule;
use Illuminate\Foundation\Http\FormRequest;

/**
 * Validasi POST /api/circles/join {invite_code}.
 */
class JoinCircleRequest extends FormRequest
{
    public function authorize(): bool
    {
        return $this->user() !== null;
    }

    protected function prepareForValidation(): void
    {
        if (is_string($this->invite_code)) {
            $this->merge(['invite_code' => app(InviteCode::class)->normalize($this->invite_code)]);
        }
    }

    /**
     * @return array<string, ValidationRule|array<mixed>|string>
     */
    public function rules(): array
    {
        return [
            'invite_code' => ['required', 'string', 'size:'.InviteCode::LENGTH],
        ];
    }

    /**
     * @return array<string, string>
     */
    public function messages(): array
    {
        return [
            'invite_code.size' => 'Kode undangan terdiri dari 6 karakter.',
        ];
    }

    /**
     * @return array<string, string>
     */
    public function attributes(): array
    {
        return ['invite_code' => 'kode undangan'];
    }
}
