<?php

namespace App\Events;

use App\Models\Nudge;
use Illuminate\Contracts\Events\ShouldDispatchAfterCommit;
use Illuminate\Foundation\Events\Dispatchable;

/**
 * Seorang anggota mencolek anggota lain (N4). Fase 5 menambah siaran realtime.
 */
class NudgeSent implements ShouldDispatchAfterCommit
{
    use Dispatchable;

    public function __construct(public Nudge $nudge) {}
}
