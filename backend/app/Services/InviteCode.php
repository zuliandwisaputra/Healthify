<?php

namespace App\Services;

use App\Models\Circle;

/**
 * Kode undangan circle 6 karakter (PRD FR-4.1).
 * Tanpa huruf/angka yang mudah tertukar (0/O, 1/I/L) agar mudah diketik ulang.
 */
class InviteCode
{
    public const ALPHABET = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';

    public const LENGTH = 6;

    /**
     * Kode acak yang belum dipakai circle lain.
     */
    public function generate(): string
    {
        do {
            $code = '';
            for ($i = 0; $i < self::LENGTH; $i++) {
                $code .= self::ALPHABET[random_int(0, strlen(self::ALPHABET) - 1)];
            }
        } while (Circle::query()->where('invite_code', $code)->exists());

        return $code;
    }

    /**
     * Rapikan kode yang diketik user: huruf besar, tanpa spasi/tanda hubung.
     */
    public function normalize(string $input): string
    {
        return strtoupper((string) preg_replace('/[^A-Za-z0-9]/', '', $input));
    }
}
