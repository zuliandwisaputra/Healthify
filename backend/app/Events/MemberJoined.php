<?php

namespace App\Events;

use App\Models\Circle;
use App\Models\User;
use Illuminate\Contracts\Events\ShouldDispatchAfterCommit;
use Illuminate\Foundation\Events\Dispatchable;

/**
 * User baru bergabung ke circle lewat kode undangan (N6).
 */
class MemberJoined implements ShouldDispatchAfterCommit
{
    use Dispatchable;

    public function __construct(public Circle $circle, public User $member) {}
}
