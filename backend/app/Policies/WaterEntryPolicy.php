<?php

namespace App\Policies;

use App\Models\User;
use App\Models\WaterEntry;
use Illuminate\Auth\Access\Response;

/**
 * Hanya pemilik yang boleh menghapus input air.
 * Data milik user lain dibalas 404 (bukan 403) agar keberadaannya tidak bocor.
 */
class WaterEntryPolicy
{
    public function delete(User $user, WaterEntry $waterEntry): Response
    {
        return $this->owns($user, $waterEntry);
    }

    private function owns(User $user, WaterEntry $waterEntry): Response
    {
        return $user->id === $waterEntry->user_id
            ? Response::allow()
            : Response::denyAsNotFound();
    }
}
