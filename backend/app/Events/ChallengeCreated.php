<?php

namespace App\Events;

use App\Models\Challenge;
use Illuminate\Contracts\Events\ShouldDispatchAfterCommit;
use Illuminate\Foundation\Events\Dispatchable;

/**
 * Tantangan baru dibuat di circle (N6).
 */
class ChallengeCreated implements ShouldDispatchAfterCommit
{
    use Dispatchable;

    public function __construct(public Challenge $challenge) {}
}
