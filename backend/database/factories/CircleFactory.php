<?php

namespace Database\Factories;

use App\Enums\CircleRole;
use App\Models\Circle;
use App\Models\User;
use App\Services\InviteCode;
use Illuminate\Database\Eloquent\Factories\Factory;

/**
 * @extends Factory<Circle>
 */
class CircleFactory extends Factory
{
    /**
     * @return array<string, mixed>
     */
    public function definition(): array
    {
        return [
            'owner_id' => User::factory(),
            'name' => 'Keluarga '.fake()->lastName(),
            'icon' => 'family',
            'invite_code' => fake()->unique()->regexify('['.InviteCode::ALPHABET.']{6}'),
        ];
    }

    /**
     * Pemilik otomatis menjadi anggota berperan owner.
     */
    public function configure(): static
    {
        return $this->afterCreating(function (Circle $circle) {
            $circle->addMember($circle->owner, CircleRole::Owner);
        });
    }
}
