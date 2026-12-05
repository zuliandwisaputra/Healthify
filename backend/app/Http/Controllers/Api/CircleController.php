<?php

namespace App\Http\Controllers\Api;

use App\Enums\ActivityType;
use App\Enums\CircleRole;
use App\Http\Controllers\Controller;
use App\Http\Requests\CircleRequest;
use App\Http\Resources\CircleResource;
use App\Models\Circle;
use App\Services\CircleFeed;
use App\Services\CircleOverview;
use App\Services\InviteCode;
use App\Support\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Arr;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Gate;

/**
 * CRUD Health Circle (PRD FR-4.1, FR-4.2).
 */
class CircleController extends Controller
{
    public function __construct(
        private InviteCode $inviteCode,
        private CircleOverview $overview,
        private CircleFeed $feed,
    ) {}

    /**
     * GET /api/circles (CRUD: Read) — circle yang diikuti user.
     */
    public function index(Request $request): JsonResponse
    {
        $circles = $request->user()->circles()
            ->with('members.user:id,name,avatar_url')
            ->orderBy('circle_members.joined_at')
            ->get();

        return ApiResponse::success(CircleResource::collection($circles));
    }

    /**
     * POST /api/circles (CRUD: Create) — pembuat otomatis jadi pemilik.
     */
    public function store(CircleRequest $request): JsonResponse
    {
        $user = $request->user();

        $circle = DB::transaction(function () use ($request, $user) {
            $circle = Circle::query()->create([
                'owner_id' => $user->id,
                'name' => $request->validated('name'),
                'icon' => $request->validated('icon') ?? 'family',
                'invite_code' => $this->inviteCode->generate(),
            ]);
            $circle->addMember($user, CircleRole::Owner);
            $this->feed->record($circle, $user, ActivityType::CircleCreated);

            return $circle;
        });

        return ApiResponse::success($this->overview->build($circle, $user), 'Circle dibuat.', 201);
    }

    /**
     * GET /api/circles/{id} (CRUD: Read) — anggota, data yang dibagikan, pendamping.
     */
    public function show(Request $request, Circle $circle): JsonResponse
    {
        Gate::authorize('view', $circle);

        return ApiResponse::success($this->overview->build($circle, $request->user()));
    }

    /**
     * PUT /api/circles/{id} (CRUD: Update) — ganti nama/ikon atau buat kode baru.
     */
    public function update(CircleRequest $request, Circle $circle): JsonResponse
    {
        Gate::authorize('update', $circle);

        $data = Arr::only($request->validated(), ['name', 'icon']);
        if ($request->boolean('regenerate_code')) {
            $data['invite_code'] = $this->inviteCode->generate();
        }
        $circle->update($data);

        return ApiResponse::success($this->overview->build($circle, $request->user()), 'Circle diperbarui.');
    }

    /**
     * DELETE /api/circles/{id} (CRUD: Delete) — anggota, feed, tantangan ikut terhapus.
     */
    public function destroy(Circle $circle): JsonResponse
    {
        Gate::authorize('delete', $circle);

        $circle->delete();

        return ApiResponse::success(null, 'Circle dihapus.');
    }
}
