<?php

use App\Models\CaregiverLink;
use App\Models\Challenge;
use App\Models\Circle;
use App\Models\User;
use Illuminate\Support\Facades\Broadcast;

/*
| WebSocket (Laravel Reverb): siapa yang boleh mendengarkan channel privat
| (PRD bagian 8). Aplikasi meminta izin ke POST /api/broadcasting/auth
| dengan token Sanctum; selain yang diizinkan di sini → 403.
*/

// S7 Circle Feed: feed, colek, anggota baru — hanya anggota circle.
Broadcast::channel('circle.{circle}', function (User $user, Circle $circle): bool {
    return $circle->hasMember($user);
});

// S9 Leaderboard: hanya anggota circle tempat tantangan itu dibuat.
Broadcast::channel('challenge.{challenge}', function (User $user, Challenge $challenge): bool {
    return $challenge->circle->hasMember($user);
});

// S12 Pantau Pendamping: pendamping orang itu, dan orangnya sendiri
// (agar daftar dosis di HP-nya ikut berubah saat scheduler menandai terlewat).
Broadcast::channel('caregiver.{patient}', function (User $user, User $patient): bool {
    return $user->is($patient)
        || CaregiverLink::query()
            ->where('caregiver_id', $user->id)
            ->where('patient_id', $patient->id)
            ->exists();
});
