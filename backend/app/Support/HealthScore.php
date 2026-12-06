<?php

namespace App\Support;

/**
 * Rumus Skor Sehat 0–100 (PRD M2). Sama persis dengan
 * mobile/lib/core/health_score.dart; versi server dipakai untuk data demo.
 *
 * Tiap komponen = bobot × min(capaian/target, 1):
 * langkah 25, air 20, tidur 20 (penuh di 7–9 jam), mood 15, obat 20.
 * Tanpa jadwal obat, 80 poin lainnya diskalakan ke 100.
 * Komponen yang belum dicatat bernilai 0.
 */
class HealthScore
{
    public const STEPS_WEIGHT = 25;

    public const WATER_WEIGHT = 20;

    public const SLEEP_WEIGHT = 20;

    public const MOOD_WEIGHT = 15;

    public const MEDICATION_WEIGHT = 20;

    public static function calculate(
        int $steps,
        int $stepGoal,
        int $waterMl,
        int $waterGoalMl,
        ?int $sleepMinutes,
        ?int $mood,
        int $dosesTaken,
        int $dosesTotal,
    ): int {
        $score = self::STEPS_WEIGHT * self::ratio($steps, $stepGoal)
            + self::WATER_WEIGHT * self::ratio($waterMl, $waterGoalMl)
            + self::SLEEP_WEIGHT * self::sleepRatio($sleepMinutes)
            + self::MOOD_WEIGHT * ($mood === null ? 0 : self::ratio($mood, 5));

        if ($dosesTotal === 0) {
            return (int) round($score * 100 / 80);
        }

        return (int) round($score + self::MEDICATION_WEIGHT * self::ratio($dosesTaken, $dosesTotal));
    }

    /**
     * Tidur penuh di 7–9 jam; di bawahnya jam/7, di atasnya 9/jam.
     */
    public static function sleepRatio(?int $minutes): float
    {
        if ($minutes === null || $minutes <= 0) {
            return 0.0;
        }

        $hours = $minutes / 60;

        return match (true) {
            $hours < 7 => $hours / 7,
            $hours > 9 => 9 / $hours,
            default => 1.0,
        };
    }

    private static function ratio(int|float $value, int|float $target): float
    {
        if ($target <= 0) {
            return 0.0;
        }

        return max(0.0, min($value / $target, 1.0));
    }
}
