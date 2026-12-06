<?php

namespace Database\Factories;

use App\Models\Medication;
use App\Models\User;
use Illuminate\Database\Eloquent\Factories\Factory;

/**
 * @extends Factory<Medication>
 */
class MedicationFactory extends Factory
{
    /**
     * @return array<string, mixed>
     */
    public function definition(): array
    {
        return [
            'user_id' => User::factory(),
            'name' => fake()->randomElement(['Amlodipine', 'Metformin', 'Vitamin D']),
            'dosage' => '1 tablet',
            'start_date' => now()->subWeek()->toDateString(),
            'end_date' => null,
            'days_of_week' => [1, 2, 3, 4, 5, 6, 7],
            'is_active' => true,
            // Dibuat seminggu lalu agar dosis hari ini (termasuk yang sudah lewat) ikut terjadwal.
            'created_at' => now()->subWeek(),
        ];
    }

    /**
     * Tambahkan jam minum, mis. ->withTimes(['07:00', '19:00']).
     *
     * @param  list<string>  $times
     */
    public function withTimes(array $times): static
    {
        return $this->afterCreating(function (Medication $medication) use ($times) {
            foreach ($times as $time) {
                $medication->times()->create(['time' => $time.':00']);
            }
        });
    }
}
