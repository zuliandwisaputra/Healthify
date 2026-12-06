<?php

namespace Database\Factories;

use App\Models\User;
use App\Models\WaterEntry;
use Illuminate\Database\Eloquent\Factories\Factory;

/**
 * @extends Factory<WaterEntry>
 */
class WaterEntryFactory extends Factory
{
    /**
     * @return array<string, mixed>
     */
    public function definition(): array
    {
        return [
            'user_id' => User::factory(),
            'log_date' => now()->toDateString(),
            'amount_ml' => fake()->randomElement([150, 250, 500]),
            'logged_at' => now(),
        ];
    }
}
