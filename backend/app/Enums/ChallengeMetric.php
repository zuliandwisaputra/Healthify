<?php

namespace App\Enums;

/**
 * Metrik tantangan bareng (PRD FR-5.1).
 */
enum ChallengeMetric: string
{
    case Steps = 'steps';
    case Water = 'water';

    /**
     * Kolom daily_logs yang dijumlahkan untuk progres tantangan.
     */
    public function column(): string
    {
        return match ($this) {
            self::Steps => 'steps',
            self::Water => 'water_ml',
        };
    }

    /**
     * Batas target harian yang masuk akal.
     *
     * @return array{int, int}
     */
    public function targetRange(): array
    {
        return match ($this) {
            self::Steps => [1000, 50000],
            self::Water => [500, 5000],
        };
    }
}
