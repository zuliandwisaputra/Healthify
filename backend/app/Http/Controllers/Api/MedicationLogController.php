<?php

namespace App\Http\Controllers\Api;

use App\Enums\MedicationStatus;
use App\Http\Controllers\Controller;
use App\Http\Requests\UpdateMedicationLogRequest;
use App\Http\Resources\MedicationLogResource;
use App\Models\MedicationLog;
use App\Services\MedicationScheduler;
use App\Support\ApiResponse;
use Carbon\CarbonImmutable;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Gate;

/**
 * Dosis obat hari ini dan penandaan diminum/dilewati (PRD FR-6.3).
 */
class MedicationLogController extends Controller
{
    public function __construct(private MedicationScheduler $scheduler) {}

    /**
     * GET /api/medication-logs/today (CRUD: Read).
     */
    public function today(Request $request): JsonResponse
    {
        $today = CarbonImmutable::today();
        $this->scheduler->ensureLogsForDate($request->user(), $today);

        $logs = $request->user()->medicationLogs()
            ->whereBetween('scheduled_at', [$today->startOfDay(), $today->endOfDay()])
            ->with('medication')
            ->orderBy('scheduled_at')
            ->get();

        return ApiResponse::success(MedicationLogResource::collection($logs));
    }

    /**
     * PATCH /api/medication-logs/{id} (CRUD: Update) — taken / skipped / pending (batal).
     */
    public function update(UpdateMedicationLogRequest $request, MedicationLog $medicationLog): JsonResponse
    {
        Gate::authorize('update', $medicationLog);

        $status = MedicationStatus::from($request->validated('status'));

        $medicationLog->update([
            'status' => $status,
            'taken_at' => $status === MedicationStatus::Taken ? now() : null,
        ]);

        $message = match ($status) {
            MedicationStatus::Taken => 'Ditandai sudah diminum.',
            MedicationStatus::Skipped => 'Ditandai dilewati.',
            default => 'Tanda dibatalkan.',
        };

        return ApiResponse::success(new MedicationLogResource($medicationLog->load('medication')), $message);
    }
}
