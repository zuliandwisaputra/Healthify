<?php

namespace App\Observers;

use App\Enums\ActivityType;
use App\Models\DailyLog;
use App\Services\ChallengeProgress;
use App\Services\CircleFeed;
use Carbon\CarbonImmutable;

/**
 * Setiap catatan harian berubah (sinkron langkah, input air, edit catatan):
 * progres tantangan dihitung ulang, dan feed circle diberi kabar saat
 * target langkah/air hari ini tercapai (sekali sehari).
 */
class DailyLogObserver
{
    public function __construct(
        private ChallengeProgress $progress,
        private CircleFeed $feed,
    ) {}

    public function saved(DailyLog $log): void
    {
        if (! $log->wasRecentlyCreated && ! $log->wasChanged(['steps', 'water_ml'])) {
            return;
        }

        $this->progress->refreshForUser($log->user, $log->log_date);

        if (! $log->log_date->isSameDay(CarbonImmutable::today())) {
            return;
        }

        $settings = $log->user->settingsOrDefault();
        if ($this->crossed($log, 'steps', $settings->step_goal)) {
            $this->feed->recordInAllCircles($log->user, ActivityType::StepsGoal, ['goal' => $settings->step_goal], oncePerDay: true);
        }
        if ($this->crossed($log, 'water_ml', $settings->water_goal_ml)) {
            $this->feed->recordInAllCircles($log->user, ActivityType::WaterGoal, ['goal' => $settings->water_goal_ml], oncePerDay: true);
        }
    }

    public function deleted(DailyLog $log): void
    {
        $this->progress->refreshForUser($log->user, $log->log_date);
    }

    /**
     * Nilai baru mencapai target, padahal sebelumnya belum.
     */
    private function crossed(DailyLog $log, string $column, int $goal): bool
    {
        $before = $log->wasRecentlyCreated ? 0 : (int) $log->getOriginal($column);

        return $before < $goal && (int) $log->{$column} >= $goal;
    }
}
