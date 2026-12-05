<?php

namespace App\Policies;

use App\Models\AppNotification;
use App\Models\User;
use Illuminate\Auth\Access\Response;

/**
 * Notifikasi hanya bisa diubah/dihapus pemiliknya; milik user lain → 404.
 */
class AppNotificationPolicy
{
    public function update(User $user, AppNotification $notification): Response
    {
        return $this->owns($user, $notification);
    }

    public function delete(User $user, AppNotification $notification): Response
    {
        return $this->owns($user, $notification);
    }

    private function owns(User $user, AppNotification $notification): Response
    {
        return $user->id === $notification->user_id
            ? Response::allow()
            : Response::denyAsNotFound();
    }
}
