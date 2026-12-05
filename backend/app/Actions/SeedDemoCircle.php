<?php

namespace App\Actions;

use App\Enums\ActivityType;
use App\Enums\CircleRole;
use App\Models\Challenge;
use App\Models\Circle;
use App\Models\User;
use App\Services\ChallengeProgress;
use App\Services\InviteCode;
use Carbon\CarbonImmutable;
use Illuminate\Support\Facades\DB;

/**
 * Circle demo (PRD Fase 3) untuk screenshot laporan saat belum ada akun
 * kedua: "Keluarga Demo" berisi 2 anggota palsu (Ibu Sari & Raka), user
 * sebagai pendamping Ibu Sari, tantangan langkah yang sedang berjalan, dan
 * feed aktivitas. Aman dijalankan berulang.
 */
class SeedDemoCircle
{
    public function __construct(
        private SeedDemoData $seedDemoData,
        private InviteCode $inviteCode,
        private ChallengeProgress $progress,
    ) {}

    /**
     * @return array{circle: Circle, members: int, activities: int}
     */
    public function __invoke(User $user): array
    {
        $sari = $this->demoMember('sari.demo@healthify.test', 'Ibu Sari (demo)', 'female', ['score', 'steps', 'medication']);
        $raka = $this->demoMember('raka.demo@healthify.test', 'Raka (demo)', 'male', ['score', 'steps', 'water']);

        // Catatan hari ini (sebagian) agar kartu anggota ada isinya.
        $sari->dailyLogs()->updateOrCreate(['log_date' => today()->toDateString()], ['steps' => 4200, 'water_ml' => 750, 'health_score' => 58]);
        $raka->dailyLogs()->updateOrCreate(['log_date' => today()->toDateString()], ['steps' => 9100, 'water_ml' => 1500, 'health_score' => 74]);

        return DB::transaction(function () use ($user, $sari, $raka) {
            $circle = Circle::query()->firstOrCreate(
                ['owner_id' => $user->id, 'name' => 'Keluarga Demo'],
                ['icon' => 'family', 'invite_code' => $this->inviteCode->generate()],
            );
            $circle->addMember($user, CircleRole::Owner);
            $circle->addMember($sari);
            $circle->addMember($raka);

            // User menjadi pendamping Ibu Sari → layar Pantau Pendamping ada isinya.
            $circle->caregiverLinks()->firstOrCreate(['caregiver_id' => $user->id, 'patient_id' => $sari->id]);

            $start = CarbonImmutable::today()->subDays(3);
            $challenge = $circle->challenges()->firstOrCreate(
                ['title' => '7 hari 8.000 langkah'],
                [
                    'creator_id' => $raka->id,
                    'metric' => 'steps',
                    'daily_target' => 8000,
                    'start_date' => $start->toDateString(),
                    'end_date' => $start->addDays(6)->toDateString(),
                ],
            );
            foreach ([$raka, $sari, $user] as $member) {
                $participant = $challenge->participants()->firstOrCreate(['user_id' => $member->id]);
                $this->progress->refresh($participant->setRelation('challenge', $challenge));
            }

            $activities = $this->seedFeed($circle, $challenge, $user, $sari, $raka);

            return ['circle' => $circle, 'members' => $circle->members()->count(), 'activities' => $activities];
        });
    }

    /**
     * @param  list<string>  $shared
     */
    private function demoMember(string $email, string $name, string $gender, array $shared): User
    {
        $member = User::query()->firstOrCreate(['email' => $email], [
            'name' => $name,
            'gender' => $gender,
            'birth_date' => $gender === 'female' ? '1972-08-17' : '2005-03-09',
            'height_cm' => $gender === 'female' ? 158 : 171,
        ]);
        $member->settingsOrDefault()->update(['share_metrics' => $shared]);
        ($this->seedDemoData)($member, 7);

        return $member;
    }

    /**
     * Feed contoh dengan waktu berurutan (data lama circle ini diganti).
     */
    private function seedFeed(Circle $circle, Challenge $challenge, User $user, User $sari, User $raka): int
    {
        $circle->activities()->delete();
        $circle->nudges()->delete();

        $now = CarbonImmutable::now();
        $start = $challenge->start_date;
        $challengePayload = ['challenge_id' => $challenge->id, 'title' => $challenge->title];

        $items = [
            [$user, ActivityType::CircleCreated, [], $start->subDay()->setTime(19, 0)],
            [$sari, ActivityType::MemberJoined, [], $start->subDay()->setTime(19, 12)],
            [$raka, ActivityType::MemberJoined, [], $start->subDay()->setTime(20, 3)],
            [$raka, ActivityType::ChallengeCreated, $challengePayload, $start->setTime(6, 30)],
            [$sari, ActivityType::ChallengeJoined, $challengePayload, $start->setTime(7, 2)],
            [$user, ActivityType::ChallengeJoined, $challengePayload, $start->setTime(7, 45)],
            [$raka, ActivityType::StepsGoal, ['goal' => 8000], $now->subDay()->setTime(17, 20)],
            [$sari, ActivityType::MedicationTaken, ['period' => 'pagi'], $now->setTime(7, 10)],
            [$raka, ActivityType::Nudge, ['to_user_id' => $user->id, 'to_name' => $user->name, 'message' => 'Ayo jalan sore bareng!'], $now->setTime(8, 30)],
            [$raka, ActivityType::StepsGoal, ['goal' => 8000], $now->setTime(9, 5)],
        ];

        $count = 0;
        foreach ($items as [$actor, $type, $payload, $at]) {
            if ($at->greaterThan($now)) {
                $at = $now->subMinutes(10 - $count);
            }
            $circle->activities()->make(['user_id' => $actor->id, 'type' => $type, 'payload' => $payload ?: null])
                ->forceFill(['created_at' => $at, 'updated_at' => $at])
                ->save();
            $count++;
        }

        $circle->nudges()->make(['from_user_id' => $raka->id, 'to_user_id' => $user->id, 'message' => 'Ayo jalan sore bareng!'])
            ->forceFill(['created_at' => $now->setTime(8, 30)->min($now)])
            ->save();

        return $count;
    }
}
