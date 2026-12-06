<?php

namespace App\Http\Controllers\Api;

use App\Enums\ActivityType;
use App\Events\NudgeSent;
use App\Http\Controllers\Controller;
use App\Http\Requests\StoreNudgeRequest;
use App\Models\Circle;
use App\Models\Nudge;
use App\Models\User;
use App\Services\CircleFeed;
use App\Services\CircleOverview;
use App\Support\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Gate;
use Illuminate\Validation\ValidationException;

/**
 * POST /api/circles/{id}/nudges (CRUD: Create) — Colek anggota circle
 * (PRD FR-4.4), maksimal 3 kali per orang per hari.
 * Penerima mendapat push notification FCM (N4) lewat event NudgeSent.
 */
class NudgeController extends Controller
{
    public function __construct(private CircleFeed $feed) {}

    public function store(StoreNudgeRequest $request, Circle $circle): JsonResponse
    {
        Gate::authorize('view', $circle);

        $sender = $request->user();
        $recipient = User::query()->find($request->validated('to_user_id'));

        if ($recipient === null || ! $circle->hasMember($recipient)) {
            throw ValidationException::withMessages(['to_user_id' => 'Anggota tidak ditemukan di circle ini.']);
        }
        if ($recipient->id === $sender->id) {
            throw ValidationException::withMessages(['to_user_id' => 'Kamu tidak bisa mencolek diri sendiri.']);
        }

        $sentToday = Nudge::query()
            ->where('from_user_id', $sender->id)
            ->where('to_user_id', $recipient->id)
            ->where('created_at', '>=', today())
            ->count();

        if ($sentToday >= CircleOverview::NUDGES_PER_DAY) {
            return ApiResponse::error("Kamu sudah mencolek {$recipient->name} 3 kali hari ini. Coba lagi besok.", 429);
        }

        $message = $request->validated('message');

        $nudge = DB::transaction(function () use ($circle, $sender, $recipient, $message) {
            $nudge = $circle->nudges()->create([
                'from_user_id' => $sender->id,
                'to_user_id' => $recipient->id,
                'message' => $message,
            ]);
            $this->feed->record($circle, $sender, ActivityType::Nudge, array_filter([
                'to_user_id' => $recipient->id,
                'to_name' => $recipient->name,
                'message' => $message,
            ]));

            return $nudge;
        });

        // FCM N4: listener SendNudgeNotification mengirim push ke yang dicolek.
        NudgeSent::dispatch($nudge);

        return ApiResponse::success([
            'id' => $nudge->id,
            'to_user_id' => $recipient->id,
            'nudges_left' => CircleOverview::NUDGES_PER_DAY - $sentToday - 1,
        ], "Kamu mencolek {$recipient->name}.", 201);
    }
}
