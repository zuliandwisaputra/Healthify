<?php

namespace App\Support;

use Carbon\CarbonImmutable;
use Carbon\Exceptions\InvalidFormatException;
use Illuminate\Validation\ValidationException;

/**
 * Validasi tanggal catatan dari URL, mis. /api/daily-logs/2026-12-03.
 */
class LogDate
{
    public static function parse(string $value): CarbonImmutable
    {
        try {
            $date = CarbonImmutable::createFromFormat('!Y-m-d', $value);
        } catch (InvalidFormatException) {
            $date = null;
        }

        if ($date === null || $date->format('Y-m-d') !== $value) {
            throw ValidationException::withMessages(['date' => 'Tanggal tidak valid.']);
        }

        if ($date->isAfter(CarbonImmutable::today())) {
            throw ValidationException::withMessages(['date' => 'Tanggal tidak boleh di masa depan.']);
        }

        return $date;
    }
}
