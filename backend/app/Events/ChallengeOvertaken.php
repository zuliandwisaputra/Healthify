<?php

namespace App\Events;

use App\Models\Challenge;
use App\Models\User;
use Illuminate\Contracts\Events\ShouldDispatchAfterCommit;
use Illuminate\Foundation\Events\Dispatchable;

/**
 * Peringkat $overtaken di tantangan turun karena disalip $overtaker (N5).
 * Dipicu App\Services\ChallengeProgress saat progres peserta bertambah.
 */
class ChallengeOvertaken implements ShouldDispatchAfterCommit
{
    use Dispatchable;

    public function __construct(
        public Challenge $challenge,
        public User $overtaker,
        public User $overtaken,
        public int $newRank,
    ) {}
}
