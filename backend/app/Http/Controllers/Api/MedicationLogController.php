<?php

namespace App\Http\Controllers\Api;

use App\Enums\ActivityType;
use App\Enums\MedicationStatus;
use App\Events\MedicationStatusChanged;
use App\Http\Controllers\Controller;
use App\Http\Requests\UpdateMedicationLogRequest;
use App\Http\Resources\MedicationLogResource;
use App\Models\MedicationLog;
use App\Services\CircleFeed;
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
    public function __construct(
        private MedicationScheduler $scheduler,
        private CircleFeed $feed,
    ) {}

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
        $previous = $medicationLog->status;
        $wasTaken = $previous === MedicationStatus::Taken;

        $medicationLog->update([
            'status' => $status,
            'taken_at' => $status === MedicationStatus::Taken ? now() : null,
        ]);

        // Kabar ke feed circle (hanya jika user membagikan metrik "obat"),
        // tanpa nama obat: "Bu Sari sudah minum obat pagi".
        if ($status === MedicationStatus::Taken && ! $wasTaken) {
            $this->feed->recordInAllCircles($request->user(), ActivityType::MedicationTaken, [
                'period' => $this->period($medicationLog->scheduled_at->hour),
            ]);
        }

        // WebSocket: layar Pantau Pendamping (S12) di HP pendamping ikut berubah.
        if ($status !== $previous) {
            MedicationStatusChanged::dispatch($medicationLog);
        }

        $message = match ($status) {
            MedicationStatus::Taken => 'Ditandai sudah diminum.',
            MedicationStatus::Skipped => 'Ditandai dilewati.',
            default => 'Tanda dibatalkan.',
        };

        return ApiResponse::success(new MedicationLogResource($medicationLog->load('medication')), $message);
    }

    private function period(int $hour): string
    {
        return match (true) {
            $hour < 11 => 'pagi',
            $hour < 15 => 'siang',
            $hour < 18 => 'sore',
            default => 'malam',
        };
    }
}
