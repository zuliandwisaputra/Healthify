<?php

namespace App\Http\Requests;

use App\Enums\ChallengeMetric;
use App\Models\Challenge;
use Carbon\CarbonImmutable;
use Illuminate\Contracts\Validation\ValidationRule;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;
use Illuminate\Validation\Validator;

/**
 * Validasi POST /api/challenges dan PUT /api/challenges/{id}
 * (PRD FR-5.1: jenis langkah/air, target harian, durasi 3–30 hari).
 */
class ChallengeRequest extends FormRequest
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
        $today = CarbonImmutable::today();

        return [
            'circle_id' => [$this->isMethod('POST') ? 'required' : 'prohibited', 'integer'],
            'title' => ['required', 'string', 'min:3', 'max:60'],
            'metric' => ['required', Rule::enum(ChallengeMetric::class)],
            'daily_target' => ['required', 'integer', 'min:1'],
            'start_date' => [
                'required',
                'date_format:Y-m-d',
                'after_or_equal:'.$today->toDateString(),
                'before_or_equal:'.$today->addDays(30)->toDateString(),
            ],
            'end_date' => ['required', 'date_format:Y-m-d', 'after_or_equal:start_date'],
        ];
    }

    /**
     * Cek lanjutan: rentang target sesuai metrik & durasi 3–30 hari.
     *
     * @return array<int, \Closure(Validator): void>
     */
    public function after(): array
    {
        return [
            function (Validator $validator) {
                if ($validator->errors()->isNotEmpty()) {
                    return;
                }

                $metric = ChallengeMetric::from($this->input('metric'));
                [$min, $max] = $metric->targetRange();
                $target = (int) $this->input('daily_target');
                if ($target < $min || $target > $max) {
                    $unit = $metric === ChallengeMetric::Steps ? 'langkah' : 'ml';
                    $validator->errors()->add('daily_target', 'Target harian harus antara '
                        .number_format($min, 0, ',', '.').'–'.number_format($max, 0, ',', '.')." {$unit}.");
                }

                $days = CarbonImmutable::parse($this->input('start_date'))
                    ->diffInDays(CarbonImmutable::parse($this->input('end_date'))) + 1;
                if ($days < Challenge::MIN_DAYS || $days > Challenge::MAX_DAYS) {
                    $validator->errors()->add('end_date', 'Durasi tantangan harus 3–30 hari.');
                }
            },
        ];
    }

    /**
     * @return array<string, string>
     */
    public function messages(): array
    {
        return [
            'start_date.after_or_equal' => 'Tanggal mulai paling cepat hari ini.',
            'start_date.before_or_equal' => 'Tanggal mulai paling lambat 30 hari lagi.',
        ];
    }

    /**
     * @return array<string, string>
     */
    public function attributes(): array
    {
        return [
            'circle_id' => 'circle',
            'title' => 'judul',
            'metric' => 'jenis tantangan',
            'daily_target' => 'target harian',
            'start_date' => 'tanggal mulai',
            'end_date' => 'tanggal selesai',
        ];
    }
}
