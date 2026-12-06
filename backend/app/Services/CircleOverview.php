<?php

namespace App\Services;

use App\Enums\CircleRole;
use App\Enums\MedicationStatus;
use App\Models\Circle;
use App\Models\CircleMember;
use App\Models\DailyLog;
use App\Models\MedicationLog;
use App\Models\Nudge;
use App\Models\User;
use App\Support\SharedMetrics;
use Carbon\CarbonImmutable;

/**
 * Detail circle untuk layar S8 (PRD FR-4.2, FR-4.5): anggota beserta data
 * hari ini yang MEREKA bagikan, sisa colek, dan daftar pendamping.
 */
class CircleOverview
{
    public const NUDGES_PER_DAY = 3;

    /**
     * @return array<string, mixed>
     */
    public function build(Circle $circle, User $viewer): array
    {
        $circle->loadMissing(['members.user:id,name,avatar_url', 'caregiverLinks.caregiver:id,name', 'caregiverLinks.patient:id,name']);

        $members = $circle->members->sortBy([
            fn (CircleMember $a, CircleMember $b) => ($b->role === CircleRole::Owner) <=> ($a->role === CircleRole::Owner),
            fn (CircleMember $a, CircleMember $b) => $a->joined_at <=> $b->joined_at,
        ])->values();

        $userIds = $members->pluck('user_id')->all();
        $shared = SharedMetrics::forUsers($userIds);
        $today = CarbonImmutable::today();

        $logs = DailyLog::query()
            ->whereIn('user_id', $userIds)
            ->where('log_date', $today->toDateString())
            ->get()
            ->keyBy('user_id');

        $doses = MedicationLog::query()
            ->whereIn('user_id', $userIds)
            ->whereBetween('scheduled_at', [$today->startOfDay(), $today->endOfDay()])
            ->get(['user_id', 'status'])
            ->groupBy('user_id');

        $nudgesSent = Nudge::query()
            ->where('from_user_id', $viewer->id)
            ->whereIn('to_user_id', $userIds)
            ->where('created_at', '>=', $today->startOfDay())
            ->selectRaw('to_user_id, COUNT(*) as total')
            ->groupBy('to_user_id')
            ->pluck('total', 'to_user_id');

        $myRole = $members->firstWhere('user_id', $viewer->id)?->role ?? CircleRole::Member;

        return [
            'id' => $circle->id,
            'name' => $circle->name,
            'icon' => $circle->icon,
            'invite_code' => $circle->invite_code,
            'owner_id' => $circle->owner_id,
            'my_role' => $myRole->value,
            'is_owner' => $circle->isOwnedBy($viewer),
            'member_count' => $members->count(),
            'members' => $members->map(function (CircleMember $member) use ($viewer, $shared, $logs, $doses, $nudgesSent) {
                $metrics = $shared[$member->user_id];
                $log = $logs->get($member->user_id);
                $memberDoses = $doses->get($member->user_id);
                $isMe = $member->user_id === $viewer->id;
                // Hanya metrik yang dibagikan yang dikirim; sisanya null.
                $value = fn (string $metric, mixed $data) => in_array($metric, $metrics, true) ? $data : null;

                return [
                    'user_id' => $member->user_id,
                    'name' => $member->user->name,
                    'avatar_url' => $member->user->avatar_url,
                    'role' => $member->role->value,
                    'joined_at' => $member->joined_at->toIso8601String(),
                    'is_me' => $isMe,
                    'shared' => $metrics,
                    'today' => [
                        'score' => $value('score', $log?->health_score),
                        'steps' => $value('steps', $log?->steps ?? 0),
                        'water_ml' => $value('water', $log?->water_ml ?? 0),
                        'sleep_minutes' => $value('sleep', $log?->sleep_minutes),
                        'mood' => $value('mood', $log?->mood),
                        'medication' => $value('medication', $memberDoses === null ? null : [
                            'taken' => $memberDoses->where('status', MedicationStatus::Taken)->count(),
                            'total' => $memberDoses->count(),
                        ]),
                    ],
                    'nudges_left' => $isMe ? null : max(0, self::NUDGES_PER_DAY - (int) ($nudgesSent[$member->user_id] ?? 0)),
                ];
            })->all(),
            'caregivers' => $circle->caregiverLinks->map(fn ($link) => [
                'id' => $link->id,
                'caregiver_id' => $link->caregiver_id,
                'caregiver_name' => $link->caregiver->name,
                'patient_id' => $link->patient_id,
                'patient_name' => $link->patient->name,
            ])->values()->all(),
        ];
    }
}
