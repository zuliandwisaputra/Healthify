<?php

namespace Database\Factories;

use App\Enums\NotificationType;
use App\Models\AppNotification;
use App\Models\User;
use Illuminate\Database\Eloquent\Factories\Factory;

/**
 * @extends Factory<AppNotification>
 */
class AppNotificationFactory extends Factory
{
    /**
     * @return array<string, mixed>
     */
    public function definition(): array
    {
        return [
            'user_id' => User::factory(),
            'type' => NotificationType::WaterReminder->value,
            'title' => 'Sudah minum air?',
            'body' => 'Yuk minum segelas air sekarang.',
            'data' => ['route' => '/log', 'id' => null],
            'read_at' => null,
        ];
    }

    /**
     * Notifikasi yang sudah dibaca.
     */
    public function read(): static
    {
        return $this->state(fn () => ['read_at' => now()]);
    }
}
