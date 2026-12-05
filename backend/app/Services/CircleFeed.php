<?php

namespace App\Services;

use App\Enums\ActivityType;
use App\Models\Circle;
use App\Models\CircleActivity;
use App\Models\User;
use App\Support\SharedMetrics;

/**
 * Pencatat feed aktivitas circle (PRD FR-4.3).
 * Aktivitas yang berasal dari metrik kesehatan (langkah, air, obat) hanya
 * dicatat jika user membagikan metrik itu di pengaturan privasi.
 */
class CircleFeed
{
    /**
     * Catat aktivitas di satu circle.
     *
     * @param  array<string, mixed>  $payload
     */
    public function record(Circle $circle, User $user, ActivityType $type, array $payload = []): CircleActivity
    {
        return $circle->activities()->create([
            'user_id' => $user->id,
            'type' => $type,
            'payload' => $payload ?: null,
        ]);
    }

    /**
     * Catat aktivitas ke semua circle milik user (mis. target langkah tercapai).
     * Dengan $oncePerDay, aktivitas jenis yang sama hanya dicatat sekali sehari.
     *
     * @param  array<string, mixed>  $payload
     */
    public function recordInAllCircles(User $user, ActivityType $type, array $payload = [], bool $oncePerDay = false): void
    {
        $metric = $type->requiredMetric();
        if ($metric !== null && ! SharedMetrics::userShares($user->id, $metric)) {
            return;
        }

        foreach ($user->circles()->get() as $circle) {
            $exists = $oncePerDay && $circle->activities()
                ->where('user_id', $user->id)
                ->where('type', $type)
                ->where('created_at', '>=', today())
                ->exists();

            if (! $exists) {
                $this->record($circle, $user, $type, $payload);
            }
        }
    }
}
