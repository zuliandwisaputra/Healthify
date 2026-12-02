<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\StoreWaterEntryRequest;
use App\Http\Resources\WaterEntryResource;
use App\Models\User;
use App\Models\WaterEntry;
use App\Support\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Gate;

/**
 * Input minum air (PRD FR-3.2). Setiap input disimpan terpisah agar bisa
 * dihapus satu per satu; total harian disimpan ulang di daily_logs.water_ml.
 */
class WaterEntryController extends Controller
{
    /**
     * POST /api/water-entries (CRUD: Create).
     */
    public function store(StoreWaterEntryRequest $request): JsonResponse
    {
        $user = $request->user();
        $logDate = $request->validated('log_date') ?? now()->toDateString();

        $entry = DB::transaction(function () use ($user, $request, $logDate) {
            $entry = $user->waterEntries()->create([
                'log_date' => $logDate,
                'amount_ml' => $request->validated('amount_ml'),
                'logged_at' => now(),
            ]);
            $this->refreshTotal($user, $logDate);

            return $entry;
        });

        return ApiResponse::success([
            'entry' => new WaterEntryResource($entry),
            'water_ml' => $this->total($user, $logDate),
        ], 'Air ditambahkan.', 201);
    }

    /**
     * DELETE /api/water-entries/{id} (CRUD: Delete) — untuk input yang salah.
     */
    public function destroy(Request $request, WaterEntry $waterEntry): JsonResponse
    {
        Gate::authorize('delete', $waterEntry);

        $logDate = $waterEntry->log_date->toDateString();

        DB::transaction(function () use ($request, $waterEntry, $logDate) {
            $waterEntry->delete();
            $this->refreshTotal($request->user(), $logDate);
        });

        return ApiResponse::success(['water_ml' => $this->total($request->user(), $logDate)], 'Input air dihapus.');
    }

    private function refreshTotal(User $user, string $logDate): void
    {
        $user->dailyLogs()->updateOrCreate(
            ['log_date' => $logDate],
            ['water_ml' => $this->total($user, $logDate)],
        );
    }

    private function total(User $user, string $logDate): int
    {
        return (int) $user->waterEntries()->where('log_date', $logDate)->sum('amount_ml');
    }
}
