<?php

namespace Database\Factories;

use App\Models\DailyLog;
use App\Models\User;
use Illuminate\Database\Eloquent\Factories\Factory;

/**
 * @extends Factory<DailyLog>
 */
class DailyLogFactory extends Factory
{
    /**
     * @return array<string, mixed>
     */
    public function definition(): array
    {
        return [
            'user_id' => User::factory(),
            'log_date' => now()->toDateString(),
            'steps' => fake()->numberBetween(2000, 12000),
            'water_ml' => 0,
            'sleep_minutes' => fake()->numberBetween(300, 540),
            'mood' => fake()->numberBetween(2, 5),
            'energy' => fake()->numberBetween(2, 5),
        ];
    }
}
