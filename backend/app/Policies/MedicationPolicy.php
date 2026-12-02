<?php

namespace App\Policies;

use App\Models\Medication;
use App\Models\User;
use Illuminate\Auth\Access\Response;

/**
 * Hanya pemilik yang boleh mengubah dan menghapus obat.
 * Data milik user lain dibalas 404 (bukan 403) agar keberadaannya tidak bocor.
 */
class MedicationPolicy
{
    public function update(User $user, Medication $medication): Response
    {
        return $this->owns($user, $medication);
    }

    public function delete(User $user, Medication $medication): Response
    {
        return $this->owns($user, $medication);
    }

    private function owns(User $user, Medication $medication): Response
    {
        return $user->id === $medication->user_id
            ? Response::allow()
            : Response::denyAsNotFound();
    }
}
