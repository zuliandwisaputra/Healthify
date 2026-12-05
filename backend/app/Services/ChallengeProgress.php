<?php

namespace App\Services;

use App\Models\Challenge;
use App\Models\ChallengeParticipant;
use App\Models\DailyLog;
use App\Models\User;
use Carbon\CarbonImmutable;

/**
 * Progres tantangan bareng (PRD FR-5.3).
 * Keputusan Fase 3: total progres = jumlah langkah/air harian apa adanya
 * selama periode tantangan; "hari tercapai" = hari yang memenuhi target.
 */
class ChallengeProgress
{
    /**
     * Hitung ulang semua tantangan user yang periodenya mencakup $date.
     * Dipanggil setiap catatan harian berubah (langkah, air).
     */
    public function refreshForUser(User $user, CarbonImmutable $date): void
    {
        $participants = ChallengeParticipant::query()
            ->where('user_id', $user->id)
            ->whereHas('challenge', fn ($query) => $query
                ->where('start_date', '<=', $date->toDateString())
                ->where('end_date', '>=', $date->toDateString()))
            ->with('challenge')
            ->get();

        foreach ($participants as $participant) {
            $this->refresh($participant);
        }
    }

    /**
     * Hitung ulang total progres satu peserta dari daily_logs.
     */
    public function refresh(ChallengeParticipant $participant): void
    {
        $challenge = $participant->challenge;

        $total = (int) DailyLog::query()
            ->where('user_id', $participant->user_id)
            ->whereBetween('log_date', [$challenge->start_date->toDateString(), $challenge->end_date->toDateString()])
            ->sum($challenge->metric->column());

        if ($participant->total_progress !== $total) {
            $participant->update(['total_progress' => $total]);
        }
    }

    /**
     * Leaderboard terurut total progres (peringkat sama jika total sama).
     *
     * @return list<array{rank: int, user_id: int, name: string, avatar_url: ?string, total_progress: int, days_met: int, is_me: bool}>
     */
    public function leaderboard(Challenge $challenge, User $viewer): array
    {
        $participants = $challenge->participants()
            ->with('user:id,name,avatar_url')
            ->orderByDesc('total_progress')
            ->orderBy('created_at')
            ->get();

        $daysMet = $this->daysMet($challenge, $participants->pluck('user_id')->all());

        $entries = [];
        $rank = 0;
        $previous = null;
        foreach ($participants as $index => $participant) {
            if ($participant->total_progress !== $previous) {
                $rank = $index + 1;
                $previous = $participant->total_progress;
            }

            $entries[] = [
                'rank' => $rank,
                'user_id' => $participant->user_id,
                'name' => $participant->user->name,
                'avatar_url' => $participant->user->avatar_url,
                'total_progress' => $participant->total_progress,
                'days_met' => $daysMet[$participant->user_id] ?? 0,
                'is_me' => $participant->user_id === $viewer->id,
            ];
        }

        return $entries;
    }

    /**
     * Jumlah hari target tercapai per peserta.
     *
     * @param  list<int>  $userIds
     * @return array<int, int>
     */
    private function daysMet(Challenge $challenge, array $userIds): array
    {
        if ($userIds === []) {
            return [];
        }

        // Nama kolom berasal dari enum (bukan input user), target lewat binding.
        $column = $challenge->metric->column();

        return DailyLog::query()
            ->whereIn('user_id', $userIds)
            ->whereBetween('log_date', [$challenge->start_date->toDateString(), $challenge->end_date->toDateString()])
            ->where($column, '>=', $challenge->daily_target)
            ->groupBy('user_id')
            ->selectRaw('user_id, COUNT(*) as days')
            ->pluck('days', 'user_id')
            ->map(fn ($days) => (int) $days)
            ->all();
    }
}
