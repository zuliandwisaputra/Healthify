<?php

namespace App\Policies;

use App\Models\MedicationLog;
use App\Models\User;
use Illuminate\Auth\Access\Response;

/**
 * Hanya pemilik yang boleh menandai dosis (pendamping hanya melihat, Fase 3).
 * Data milik user lain dibalas 404 (bukan 403) agar keberadaannya tidak bocor.
 */
class MedicationLogPolicy
{
    public function update(User $user, MedicationLog $medicationLog): Response
    {
        return $this->owns($user, $medicationLog);
    }

    private function owns(User $user, MedicationLog $medicationLog): Response
    {
        return $user->id === $medicationLog->user_id
            ? Response::allow()
            : Response::denyAsNotFound();
    }
}
