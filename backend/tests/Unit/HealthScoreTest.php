<?php

namespace Tests\Unit;

use App\Support\HealthScore;
use PHPUnit\Framework\Attributes\DataProvider;
use PHPUnit\Framework\TestCase;

/**
 * Kasus yang sama diuji di mobile/test/core/health_score_test.dart agar
 * rumus server dan aplikasi selalu identik.
 */
class HealthScoreTest extends TestCase
{
    /**
     * @param  array{int, int, int, int, ?int, ?int, int, int}  $input
     */
    #[DataProvider('cases')]
    public function test_health_score(array $input, int $expected): void
    {
        $this->assertSame($expected, HealthScore::calculate(...$input));
    }

    /**
     * @return array<string, array{array{int, int, int, int, ?int, ?int, int, int}, int}>
     */
    public static function cases(): array
    {
        // [langkah, target langkah, air, target air, menit tidur, mood, dosis diminum, total dosis]
        return [
            'semua penuh dengan obat' => [[8000, 8000, 2000, 2000, 480, 5, 2, 2], 100],
            'semua penuh tanpa obat' => [[9000, 8000, 2500, 2000, 480, 5, 0, 0], 100],
            'belum mencatat apa pun' => [[0, 8000, 0, 2000, null, null, 0, 1], 0],
            'setengah langkah & air, tanpa obat' => [[4000, 8000, 1000, 2000, 480, 5, 0, 0], 72],
            'tidur 6 jam' => [[8000, 8000, 2000, 2000, 360, 5, 1, 1], 97],
            'tidur 10 jam' => [[8000, 8000, 2000, 2000, 600, 5, 1, 1], 98],
            'mood 3, satu dari dua dosis' => [[8000, 8000, 2000, 2000, 480, 3, 1, 2], 84],
        ];
    }

    public function test_sleep_ratio_is_full_between_seven_and_nine_hours(): void
    {
        $this->assertSame(1.0, HealthScore::sleepRatio(420));
        $this->assertSame(1.0, HealthScore::sleepRatio(540));
        $this->assertEqualsWithDelta(6 / 7, HealthScore::sleepRatio(360), 0.0001);
        $this->assertEqualsWithDelta(0.9, HealthScore::sleepRatio(600), 0.0001);
        $this->assertSame(0.0, HealthScore::sleepRatio(null));
    }
}
