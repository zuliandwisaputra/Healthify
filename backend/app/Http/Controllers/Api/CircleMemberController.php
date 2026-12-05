<?php

namespace App\Http\Controllers\Api;

use App\Enums\ActivityType;
use App\Events\LeaderboardUpdated;
use App\Events\MemberJoined;
use App\Http\Controllers\Controller;
use App\Http\Requests\JoinCircleRequest;
use App\Models\Circle;
use App\Models\User;
use App\Services\CircleFeed;
use App\Services\CircleOverview;
use App\Support\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Gate;
use Illuminate\Validation\ValidationException;

/**
 * Bergabung lewat kode undangan, keluar, dan mengeluarkan anggota (PRD FR-4.1, FR-4.2).
 */
class CircleMemberController extends Controller
{
    public function __construct(
        private CircleOverview $overview,
        private CircleFeed $feed,
    ) {}

    /**
     * POST /api/circles/join {invite_code} (CRUD: Create keanggotaan).
     */
    public function join(JoinCircleRequest $request): JsonResponse
    {
        $user = $request->user();
        $circle = Circle::query()->where('invite_code', $request->validated('invite_code'))->first();

        if ($circle === null) {
            throw ValidationException::withMessages([
                'invite_code' => 'Kode undangan tidak ditemukan. Periksa lagi kodenya.',
            ]);
        }

        if ($circle->hasMember($user)) {
            return ApiResponse::success($this->overview->build($circle, $user), 'Kamu sudah menjadi anggota circle ini.');
        }

        DB::transaction(function () use ($circle, $user) {
            $circle->addMember($user);
            $this->feed->record($circle, $user, ActivityType::MemberJoined);
        });

        // FCM N6: anggota lain diberi tahu (listener SendMemberJoinedNotification).
        MemberJoined::dispatch($circle, $user);

        return ApiResponse::success($this->overview->build($circle, $user), "Berhasil bergabung ke {$circle->name}.", 201);
    }

    /**
     * DELETE /api/circles/{id}/members/{userId} (CRUD: Delete keanggotaan).
     * Pemilik mengeluarkan anggota, atau anggota keluar sendiri.
     */
    public function destroy(Request $request, Circle $circle, User $user): JsonResponse
    {
        Gate::authorize('removeMember', [$circle, $user]);

        $member = $circle->members()->where('user_id', $user->id)->first();
        if ($member === null) {
            return ApiResponse::error('Data tidak ditemukan.', 404);
        }

        $challenges = $circle->challenges()->whereHas('participants', fn ($query) => $query->where('user_id', $user->id))->get();

        DB::transaction(function () use ($circle, $user, $member) {
            // Peran pendamping & keikutsertaan tantangan di circle ini ikut dicabut.
            $circle->caregiverLinks()
                ->where(fn ($query) => $query->where('caregiver_id', $user->id)->orWhere('patient_id', $user->id))
                ->delete();
            $user->challengeParticipations()
                ->whereIn('challenge_id', $circle->challenges()->select('id'))
                ->delete();
            $member->delete();
        });

        // WebSocket: nama yang keluar hilang dari leaderboard peserta lain.
        foreach ($challenges as $challenge) {
            LeaderboardUpdated::dispatch($challenge);
        }

        $leaving = $request->user()->id === $user->id;

        return ApiResponse::success(null, $leaving ? 'Kamu keluar dari circle.' : "{$user->name} dikeluarkan dari circle.");
    }
}
