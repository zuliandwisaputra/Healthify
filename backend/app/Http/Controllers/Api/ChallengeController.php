<?php

namespace App\Http\Controllers\Api;

use App\Enums\ActivityType;
use App\Events\ChallengeCreated;
use App\Events\LeaderboardUpdated;
use App\Http\Controllers\Controller;
use App\Http\Requests\ChallengeRequest;
use App\Http\Resources\ChallengeResource;
use App\Models\Challenge;
use App\Models\Circle;
use App\Services\ChallengeProgress;
use App\Services\CircleFeed;
use App\Support\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Arr;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Gate;

/**
 * CRUD Tantangan Bareng + gabung/keluar + leaderboard (PRD FR-5.1–5.3).
 */
class ChallengeController extends Controller
{
    private const STATUS_ORDER = ['active' => 0, 'upcoming' => 1, 'finished' => 2];

    public function __construct(
        private ChallengeProgress $progress,
        private CircleFeed $feed,
    ) {}

    /**
     * GET /api/circles/{id}/challenges (CRUD: Read) — berjalan, akan datang, selesai.
     */
    public function index(Circle $circle): JsonResponse
    {
        Gate::authorize('view', $circle);

        $challenges = $circle->challenges()
            ->with(['circle', 'creator:id,name', 'participants'])
            ->orderByDesc('start_date')
            ->get()
            ->sortBy(fn (Challenge $challenge) => self::STATUS_ORDER[$challenge->status()])
            ->values();

        return ApiResponse::success(ChallengeResource::collection($challenges));
    }

    /**
     * POST /api/challenges (CRUD: Create) — pembuat otomatis ikut.
     */
    public function store(ChallengeRequest $request): JsonResponse
    {
        $user = $request->user();
        $circle = Circle::query()->findOrFail($request->validated('circle_id'));
        Gate::authorize('view', $circle);

        $challenge = DB::transaction(function () use ($request, $user, $circle) {
            $challenge = $circle->challenges()->create([
                ...Arr::except($request->validated(), 'circle_id'),
                'creator_id' => $user->id,
            ]);
            $participant = $challenge->participants()->create(['user_id' => $user->id]);
            $this->progress->refresh($participant->setRelation('challenge', $challenge));
            $this->feed->record($circle, $user, ActivityType::ChallengeCreated, ['challenge_id' => $challenge->id, 'title' => $challenge->title]);

            return $challenge;
        });

        // FCM N6: anggota circle lain diajak ikut (listener SendChallengeCreatedNotification).
        ChallengeCreated::dispatch($challenge);

        return ApiResponse::success($this->resource($challenge), 'Tantangan dibuat.', 201);
    }

    /**
     * PUT /api/challenges/{id} (CRUD: Update) — hanya sebelum tantangan dimulai.
     */
    public function update(ChallengeRequest $request, Challenge $challenge): JsonResponse
    {
        Gate::authorize('update', $challenge);

        $challenge->update($request->validated());
        foreach ($challenge->participants()->with('challenge')->get() as $participant) {
            $this->progress->refresh($participant);
        }
        // WebSocket: periode/target berubah → leaderboard di HP peserta ikut berubah.
        LeaderboardUpdated::dispatch($challenge);

        return ApiResponse::success($this->resource($challenge), 'Tantangan diperbarui.');
    }

    /**
     * DELETE /api/challenges/{id} (CRUD: Delete).
     */
    public function destroy(Challenge $challenge): JsonResponse
    {
        Gate::authorize('delete', $challenge);

        $challenge->delete();

        return ApiResponse::success(null, 'Tantangan dihapus.');
    }

    /**
     * POST /api/challenges/{id}/join — ikut tantangan yang belum selesai.
     */
    public function join(Request $request, Challenge $challenge): JsonResponse
    {
        Gate::authorize('view', $challenge);

        if ($challenge->status() === 'finished') {
            return ApiResponse::error('Tantangan ini sudah selesai.', 422);
        }

        $user = $request->user();
        $participant = $challenge->participants()->firstOrCreate(['user_id' => $user->id]);

        if ($participant->wasRecentlyCreated) {
            // Langkah/air yang sudah tercatat sejak tantangan mulai ikut dihitung.
            $this->progress->refresh($participant->setRelation('challenge', $challenge));
            $this->feed->record($challenge->circle, $user, ActivityType::ChallengeJoined, ['challenge_id' => $challenge->id, 'title' => $challenge->title]);
            LeaderboardUpdated::dispatch($challenge);
        }

        return ApiResponse::success($this->resource($challenge), 'Kamu ikut tantangan ini.');
    }

    /**
     * DELETE /api/challenges/{id}/leave — keluar dari tantangan.
     */
    public function leave(Request $request, Challenge $challenge): JsonResponse
    {
        Gate::authorize('view', $challenge);

        $removed = $challenge->participants()->where('user_id', $request->user()->id)->delete();
        if ($removed > 0) {
            LeaderboardUpdated::dispatch($challenge);
        }

        return ApiResponse::success($this->resource($challenge), 'Kamu keluar dari tantangan.');
    }

    /**
     * GET /api/challenges/{id}/leaderboard (CRUD: Read) — layar S9.
     */
    public function leaderboard(Request $request, Challenge $challenge): JsonResponse
    {
        Gate::authorize('view', $challenge);

        return ApiResponse::success([
            'challenge' => $this->resource($challenge),
            'entries' => $this->progress->leaderboard($challenge, $request->user()),
        ]);
    }

    private function resource(Challenge $challenge): ChallengeResource
    {
        return new ChallengeResource($challenge->fresh(['circle', 'creator:id,name', 'participants']));
    }
}
