<?php

namespace App\Policies;

use App\Models\CaregiverLink;
use App\Models\User;
use Illuminate\Auth\Access\Response;

/**
 * Mencabut pendamping: pemilik circle, orang yang didampingi, atau
 * pendampingnya sendiri (mundur).
 */
class CaregiverLinkPolicy
{
    public function delete(User $user, CaregiverLink $link): Response
    {
        if (! $link->circle->hasMember($user)) {
            return Response::denyAsNotFound();
        }

        return in_array($user->id, [$link->circle->owner_id, $link->patient_id, $link->caregiver_id], true)
            ? Response::allow()
            : Response::deny('Hanya pemilik circle, pendamping, atau yang didampingi yang bisa mencabut pendamping.');
    }
}
