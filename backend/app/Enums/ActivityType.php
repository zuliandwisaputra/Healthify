<?php

namespace App\Enums;

/**
 * Jenis aktivitas di feed circle (tabel circle_activities, PRD FR-4.3).
 */
enum ActivityType: string
{
    case CircleCreated = 'circle_created';
    case MemberJoined = 'member_joined';
    case StepsGoal = 'steps_goal';
    case WaterGoal = 'water_goal';
    case MedicationTaken = 'medication_taken';
    case ChallengeCreated = 'challenge_created';
    case ChallengeJoined = 'challenge_joined';
    case Nudge = 'nudge';

    /**
     * Metrik privasi (share_metrics) yang harus dibagikan agar aktivitas ini
     * boleh muncul di feed; null = selalu boleh.
     */
    public function requiredMetric(): ?string
    {
        return match ($this) {
            self::StepsGoal => 'steps',
            self::WaterGoal => 'water',
            self::MedicationTaken => 'medication',
            default => null,
        };
    }
}
