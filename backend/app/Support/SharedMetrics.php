<?php

namespace App\Support;

use App\Models\UserSetting;

/**
 * Privasi circle (PRD FR-4.5): metrik apa saja yang dibagikan tiap user.
 * Default hanya skor dan langkah. Kartu Darurat tidak pernah dibagikan.
 */
class SharedMetrics
{
    /**
     * @param  list<int>  $userIds
     * @return array<int, list<string>> user_id => metrik yang dibagikan
     */
    public static function forUsers(array $userIds): array
    {
        $settings = UserSetting::query()
            ->whereIn('user_id', $userIds)
            ->get(['user_id', 'share_metrics'])
            ->keyBy('user_id');

        $result = [];
        foreach ($userIds as $id) {
            $result[$id] = $settings->get($id)?->sharedMetrics() ?? UserSetting::DEFAULT_SHARED;
        }

        return $result;
    }

    public static function userShares(int $userId, string $metric): bool
    {
        return in_array($metric, self::forUsers([$userId])[$userId], true);
    }
}
