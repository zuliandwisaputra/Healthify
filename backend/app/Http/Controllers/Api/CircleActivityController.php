<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Resources\CircleActivityResource;
use App\Models\Circle;
use App\Models\CircleActivity;
use App\Support\ApiResponse;
use App\Support\SharedMetrics;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Gate;

/**
 * GET /api/circles/{id}/activities?before_id=&limit= (CRUD: Read) — feed circle
 * terbaru dulu (PRD FR-4.3). Realtime menyusul di Fase 5.
 */
class CircleActivityController extends Controller
{
    public function index(Request $request, Circle $circle): JsonResponse
    {
        Gate::authorize('view', $circle);

        $limit = max(1, min(50, $request->integer('limit', 30)));

        $activities = $circle->activities()
            ->with('user:id,name,avatar_url')
            ->when($request->integer('before_id') > 0, fn ($query) => $query->where('id', '<', $request->integer('before_id')))
            ->orderByDesc('id')
            ->limit($limit)
            ->get();

        // Privasi dicek ulang saat dibaca: jika user berhenti membagikan
        // langkah/air/obat, aktivitas lamanya ikut disembunyikan.
        $shared = SharedMetrics::forUsers($activities->pluck('user_id')->unique()->values()->all());
        $visible = $activities->filter(function (CircleActivity $activity) use ($shared) {
            $metric = $activity->type->requiredMetric();

            return $metric === null || in_array($metric, $shared[$activity->user_id], true);
        })->values();

        return ApiResponse::success([
            'items' => CircleActivityResource::collection($visible),
            // Untuk memuat halaman berikutnya (null = sudah habis).
            'next_before_id' => $activities->count() === $limit ? $activities->last()->id : null,
        ]);
    }
}
