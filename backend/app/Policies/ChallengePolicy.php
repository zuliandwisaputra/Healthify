<?php

namespace App\Policies;

use App\Models\Challenge;
use App\Models\User;
use Illuminate\Auth\Access\Response;

/**
 * Tantangan hanya terlihat oleh anggota circle-nya (lainnya → 404).
 * Pembuat bisa mengedit sebelum mulai; pembuat atau pemilik circle bisa menghapus.
 */
class ChallengePolicy
{
    public function view(User $user, Challenge $challenge): Response
    {
        return $challenge->circle->hasMember($user) ? Response::allow() : Response::denyAsNotFound();
    }

    public function update(User $user, Challenge $challenge): Response
    {
        if (! $challenge->circle->hasMember($user)) {
            return Response::denyAsNotFound();
        }

        if ($challenge->creator_id !== $user->id) {
            return Response::deny('Hanya pembuat tantangan yang bisa mengubahnya.');
        }

        return $challenge->hasStarted()
            ? Response::deny('Tantangan yang sudah dimulai tidak bisa diubah.')
            : Response::allow();
    }

    public function delete(User $user, Challenge $challenge): Response
    {
        if (! $challenge->circle->hasMember($user)) {
            return Response::denyAsNotFound();
        }

        return $challenge->creator_id === $user->id || $challenge->circle->isOwnedBy($user)
            ? Response::allow()
            : Response::deny('Hanya pembuat tantangan atau pemilik circle yang bisa menghapusnya.');
    }
}
