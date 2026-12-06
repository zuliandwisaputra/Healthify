<?php

namespace App\Actions;

use App\Enums\MedicationStatus;
use App\Models\Medication;
use App\Models\MedicationLog;
use App\Models\User;
use App\Support\HealthScore;
use Carbon\CarbonImmutable;
use Illuminate\Support\Facades\DB;

/**
 * Data dummy N hari terakhir (PRD Fase 2) untuk demo & screenshot laporan:
 * catatan harian, input air, 2 obat contoh, riwayat dosis, dan Skor Sehat.
 * Aman dijalankan berulang: data tanggal yang sama ditimpa, bukan digandakan.
 */
class SeedDemoData
{
    /**
     * @return array{days: int, daily_logs: int, water_entries: int, medication_logs: int}
     */
    public function __invoke(User $user, int $days = 7): array
    {
        $summary = ['days' => $days, 'daily_logs' => 0, 'water_entries' => 0, 'medication_logs' => 0];

        DB::transaction(function () use ($user, $days, &$summary) {
            $settings = $user->settingsOrDefault();
            $medications = $this->demoMedications($user, $days);
            $baseWeight = (float) ($user->dailyLogs()->whereNotNull('weight_kg')->latest('log_date')->value('weight_kg') ?? 60);

            for ($daysAgo = $days; $daysAgo >= 1; $daysAgo--) {
                $date = CarbonImmutable::today()->subDays($daysAgo);

                [$waterMl, $entryCount] = $this->seedWater($user, $date);
                [$taken, $total] = $this->seedDoses($medications, $date);

                $steps = fake()->numberBetween(3000, 11000);
                $bedTime = fake()->randomElement(['21:30', '22:00', '22:30', '23:00', '23:30', '00:15']);
                $wakeTime = fake()->randomElement(['04:45', '05:00', '05:30', '06:00', '06:30']);
                $sleepMinutes = $this->minutesBetween($bedTime, $wakeTime);
                $mood = fake()->numberBetween(2, 5);

                $user->dailyLogs()->updateOrCreate(['log_date' => $date->toDateString()], [
                    'steps' => $steps,
                    'water_ml' => $waterMl,
                    'bed_time' => $bedTime,
                    'wake_time' => $wakeTime,
                    'sleep_minutes' => $sleepMinutes,
                    'weight_kg' => round($baseWeight + fake()->randomFloat(1, -0.8, 0.8), 1),
                    'mood' => $mood,
                    'energy' => fake()->numberBetween(2, 5),
                    'note' => fake()->optional(0.3)->randomElement(['Jalan pagi keliling kompleks', 'Kurang tidur, banyak tugas', 'Badan segar']),
                    'health_score' => HealthScore::calculate(
                        $steps, $settings->step_goal, $waterMl, $settings->water_goal_ml,
                        $sleepMinutes, $mood, $taken, $total,
                    ),
                ]);

                $summary['daily_logs']++;
                $summary['water_entries'] += $entryCount;
                $summary['medication_logs'] += $total;
            }
        });

        return $summary;
    }

    /**
     * @return list<Medication>
     */
    private function demoMedications(User $user, int $days): array
    {
        $createdAt = CarbonImmutable::today()->subDays($days + 1);

        $definitions = [
            ['name' => 'Amlodipine', 'dosage' => '5 mg', 'notes' => 'Sesudah makan', 'times' => ['07:00:00', '19:00:00']],
            ['name' => 'Vitamin D3', 'dosage' => '1000 IU', 'notes' => null, 'times' => ['08:00:00']],
        ];

        return array_map(function (array $definition) use ($user, $createdAt) {
            $medication = $user->medications()->firstOrNew(['name' => $definition['name']]);

            if (! $medication->exists) {
                $medication->fill([
                    'dosage' => $definition['dosage'],
                    'notes' => $definition['notes'],
                    'start_date' => $createdAt->toDateString(),
                    'days_of_week' => [1, 2, 3, 4, 5, 6, 7],
                    'is_active' => true,
                ]);
                // Dibuat "beberapa hari lalu" agar dosis hari-hari sebelumnya sah terjadwal.
                $medication->created_at = $createdAt;
                $medication->save();
                $medication->times()->createMany(array_map(fn ($time) => ['time' => $time], $definition['times']));
            }

            return $medication->load('times');
        }, $definitions);
    }

    /**
     * @return array{int, int} total ml & jumlah input
     */
    private function seedWater(User $user, CarbonImmutable $date): array
    {
        $user->waterEntries()->where('log_date', $date->toDateString())->delete();

        $count = fake()->numberBetween(4, 9);
        $total = 0;

        for ($i = 0; $i < $count; $i++) {
            $amount = fake()->randomElement([150, 250, 250, 500]);
            $total += $amount;
            $user->waterEntries()->create([
                'log_date' => $date->toDateString(),
                'amount_ml' => $amount,
                'logged_at' => $date->setTime(7 + $i * 2, fake()->numberBetween(0, 59)),
            ]);
        }

        return [$total, $count];
    }

    /**
     * @param  list<Medication>  $medications
     * @return array{int, int} dosis diminum & total dosis
     */
    private function seedDoses(array $medications, CarbonImmutable $date): array
    {
        $taken = 0;
        $total = 0;

        foreach ($medications as $medication) {
            if (! $medication->isScheduledOn($date)) {
                continue;
            }

            foreach ($medication->times as $time) {
                $scheduledAt = CarbonImmutable::parse($date->toDateString().' '.$time->time);
                $status = fake()->randomElement([
                    ...array_fill(0, 17, MedicationStatus::Taken),
                    MedicationStatus::Missed,
                    MedicationStatus::Missed,
                    MedicationStatus::Skipped,
                ]);

                MedicationLog::query()->updateOrCreate(
                    ['medication_id' => $medication->id, 'scheduled_at' => $scheduledAt],
                    [
                        'user_id' => $medication->user_id,
                        'status' => $status,
                        'taken_at' => $status === MedicationStatus::Taken
                            ? $scheduledAt->addMinutes(fake()->numberBetween(0, 40))
                            : null,
                    ],
                );

                $total++;
                $taken += $status === MedicationStatus::Taken ? 1 : 0;
            }
        }

        return [$taken, $total];
    }

    private function minutesBetween(string $bedTime, string $wakeTime): int
    {
        [$bedH, $bedM] = array_map('intval', explode(':', $bedTime));
        [$wakeH, $wakeM] = array_map('intval', explode(':', $wakeTime));

        return ((($wakeH * 60 + $wakeM) - ($bedH * 60 + $bedM)) + 1440) % 1440;
    }
}
