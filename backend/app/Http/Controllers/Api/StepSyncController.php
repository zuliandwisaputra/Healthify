<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\SyncStepsRequest;
use App\Http\Resources\DailyLogResource;
use App\Support\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Support\Facades\DB;

/**
 * POST /api/steps/sync (CRUD: Create/Update) — aplikasi mengirim tambahan
 * langkah dari sensor sejak sinkron terakhir; server menambahkannya ke
 * total harian (maks. 100.000).
 */
class StepSyncController extends Controller
{
    public const MAX_DAILY_STEPS = 100000;

    public function __invoke(SyncStepsRequest $request): JsonResponse
    {
        $logDate = $request->validated('log_date') ?? now()->toDateString();

        $log = DB::transaction(function () use ($request, $logDate) {
            $log = $request->user()->dailyLogs()->lockForUpdate()->firstOrCreate(['log_date' => $logDate]);
            $log->steps = min(self::MAX_DAILY_STEPS, ($log->steps ?? 0) + (int) $request->validated('steps_delta'));
            $log->save();

            return $log;
        });

        return ApiResponse::success(new DailyLogResource($log), 'Langkah disinkron.');
    }
}
