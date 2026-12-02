<?php

namespace App\Casts;

use Carbon\CarbonImmutable;
use DateTimeInterface;
use Illuminate\Contracts\Database\Eloquent\CastsAttributes;
use Illuminate\Database\Eloquent\Model;

/**
 * Tanggal tanpa jam: disimpan sebagai 'Y-m-d' di semua database (MySQL & SQLite),
 * sehingga query `where('log_date', '2026-12-03')` dan unique(user_id, log_date)
 * berperilaku sama. Dibaca sebagai CarbonImmutable.
 *
 * @implements CastsAttributes<CarbonImmutable, string>
 */
class DateOnly implements CastsAttributes
{
    /**
     * @param  array<string, mixed>  $attributes
     */
    public function get(Model $model, string $key, mixed $value, array $attributes): ?CarbonImmutable
    {
        return $value === null ? null : CarbonImmutable::parse($value)->startOfDay();
    }

    /**
     * @param  array<string, mixed>  $attributes
     */
    public function set(Model $model, string $key, mixed $value, array $attributes): ?string
    {
        if ($value === null) {
            return null;
        }

        return $value instanceof DateTimeInterface
            ? $value->format('Y-m-d')
            : CarbonImmutable::parse($value)->toDateString();
    }
}
