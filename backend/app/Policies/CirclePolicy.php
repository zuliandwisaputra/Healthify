<?php

namespace App\Policies;

use App\Models\Circle;
use App\Models\User;
use Illuminate\Auth\Access\Response;

/**
 * Akses circle: hanya anggota yang bisa melihat (bukan anggota → 404 agar
 * keberadaan circle tidak bocor); hanya pemilik yang mengubah/menghapus.
 */
class CirclePolicy
{
    public function view(User $user, Circle $circle): Response
    {
        return $circle->hasMember($user) ? Response::allow() : Response::denyAsNotFound();
    }

    public function update(User $user, Circle $circle): Response
    {
        return $this->ownerOnly($user, $circle, 'Hanya pemilik circle yang bisa mengubah circle.');
    }

    public function delete(User $user, Circle $circle): Response
    {
        return $this->ownerOnly($user, $circle, 'Hanya pemilik circle yang bisa menghapus circle.');
    }

    /**
     * Pemilik mengeluarkan anggota, atau anggota keluar sendiri.
     */
    public function removeMember(User $user, Circle $circle, User $target): Response
    {
        if (! $circle->hasMember($user)) {
            return Response::denyAsNotFound();
        }

        if ($target->id === $user->id) {
            return $circle->isOwnedBy($user)
                ? Response::deny('Pemilik tidak bisa keluar dari circle. Hapus circle jika sudah tidak dipakai.')
                : Response::allow();
        }

        return $circle->isOwnedBy($user)
            ? Response::allow()
            : Response::deny('Hanya pemilik circle yang bisa mengeluarkan anggota.');
    }

    /**
     * Keputusan Fase 3: pendamping ditetapkan oleh pemilik circle ATAU oleh
     * orang yang didampingi sendiri (karena data obatnya ikut terlihat).
     */
    public function assignCaregiver(User $user, Circle $circle, int $patientId): Response
    {
        if (! $circle->hasMember($user)) {
            return Response::denyAsNotFound();
        }

        return $circle->isOwnedBy($user) || $user->id === $patientId
            ? Response::allow()
            : Response::deny('Hanya pemilik circle atau orang yang didampingi yang bisa menetapkan pendamping.');
    }

    private function ownerOnly(User $user, Circle $circle, string $message): Response
    {
        if (! $circle->hasMember($user)) {
            return Response::denyAsNotFound();
        }

        return $circle->isOwnedBy($user) ? Response::allow() : Response::deny($message);
    }
}
