<?php

namespace Database\Factories;

use App\Models\FcmToken;
use App\Models\User;
use Illuminate\Database\Eloquent\Factories\Factory;

/**
 * @extends Factory<FcmToken>
 */
class FcmTokenFactory extends Factory
{
    /**
     * @return array<string, mixed>
     */
    public function definition(): array
    {
        return [
            'user_id' => User::factory(),
            'token' => fake()->unique()->regexify('[A-Za-z0-9_-]{22}:APA91b[A-Za-z0-9_-]{60}'),
            'device_name' => fake()->randomElement(['SM A556E', 'Pixel 8', 'sdk gphone64 x86 64']),
        ];
    }
}
