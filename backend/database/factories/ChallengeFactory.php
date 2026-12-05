<?php

namespace Database\Factories;

use App\Enums\ChallengeMetric;
use App\Models\Challenge;
use App\Models\Circle;
use Illuminate\Database\Eloquent\Factories\Factory;

/**
 * @extends Factory<Challenge>
 */
class ChallengeFactory extends Factory
{
    /**
     * @return array<string, mixed>
     */
    public function definition(): array
    {
        return [
            'circle_id' => Circle::factory(),
            'creator_id' => fn (array $attributes) => Circle::query()->find($attributes['circle_id'])->owner_id,
            'title' => '7 hari 8.000 langkah',
            'metric' => ChallengeMetric::Steps,
            'daily_target' => 8000,
            'start_date' => now()->toDateString(),
            'end_date' => now()->addDays(6)->toDateString(),
        ];
    }
}
