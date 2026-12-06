<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\ListDailyLogsRequest;
use App\Http\Requests\UpsertDailyLogRequest;
use App\Http\Resources\DailyLogResource;
use App\Models\DailyLog;
use App\Models\User;
use App\Support\ApiResponse;
use App\Support\LogDate;
use Carbon\CarbonImmutable;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;

/**
 * CRUD catatan harian (tabel daily_logs). Semua query difilter user yang login.
 */
class DailyLogController extends Controller
{
    /**
     * GET /api/daily-logs?from=&to= (CRUD: Read) — default 7 hari terakhir.
     */
    public function index(ListDailyLogsRequest $request): JsonResponse
    {
        $to = $request->date('to') ?? CarbonImmutable::today();
        $from = $request->date('from') ?? $to->subDays(6);

        if ($from->diffInDays($to) > 92) {
            throw ValidationException::withMessages(['from' => 'Rentang tanggal maksimal 92 hari.']);
        }

        $logs = $request->user()->dailyLogs()
            ->whereBetween('log_date', [$from->toDateString(), $to->toDateString()])
            ->orderByDesc('log_date')
            ->get();

        return ApiResponse::success(DailyLogResource::collection($logs));
    }

    /**
     * GET /api/daily-logs/{date} (CRUD: Read) — termasuk daftar input air hari itu.
     * Jika belum ada catatan, dikembalikan catatan kosong (id = null).
     */
    public function show(Request $request, string $date): JsonResponse
    {
        $day = LogDate::parse($date);

        return ApiResponse::success(new DailyLogResource($this->withWaterEntries($request->user(), $day)));
    }

    /**
     * PUT /api/daily-logs/{date} (CRUD: Create/Update) — upsert per tanggal.
     */
    public function update(UpsertDailyLogRequest $request, string $date): JsonResponse
    {
        $day = LogDate::parse($date);
        $data = $request->validated();

        // Jika jam tidur & bangun diisi, durasi dihitung di server (lewat tengah malam aman).
        if (! empty($data['bed_time']) && ! empty($data['wake_time'])) {
            $data['sleep_minutes'] = $this->sleepMinutes($data['bed_time'], $data['wake_time']);
        }

        $log = $request->user()->dailyLogs()->updateOrCreate(
            ['log_date' => $day->toDateString()],
            $data,
        );

        return ApiResponse::success(
            new DailyLogResource($this->withWaterEntries($request->user(), $day, $log)),
            'Catatan disimpan.',
        );
    }

    /**
     * DELETE /api/daily-logs/{date} (CRUD: Delete) — hapus catatan & input air hari itu.
     */
    public function destroy(Request $request, string $date): JsonResponse
    {
        $day = LogDate::parse($date)->toDateString();
        $user = $request->user();

        // Dihapus lewat model agar observer menghitung ulang progres tantangan.
        $deleted = DB::transaction(fn () => (int) $user->dailyLogs()->where('log_date', $day)->first()?->delete()
            + $user->waterEntries()->where('log_date', $day)->delete());

        if ($deleted === 0) {
            return ApiResponse::error('Data tidak ditemukan.', 404);
        }

        return ApiResponse::success(null, 'Catatan dihapus.');
    }

    private function withWaterEntries(User $user, CarbonImmutable $day, ?DailyLog $log = null): DailyLog
    {
        $log ??= $user->dailyLogs()->where('log_date', $day->toDateString())->first()
            ?? new DailyLog(['log_date' => $day->toDateString(), 'steps' => 0, 'water_ml' => 0]);

        $entries = $user->waterEntries()
            ->where('log_date', $day->toDateString())
            ->orderBy('logged_at')
            ->get();

        return $log->setRelation('waterEntries', $entries);
    }

    private function sleepMinutes(string $bedTime, string $wakeTime): int
    {
        [$bedH, $bedM] = array_map('intval', explode(':', $bedTime));
        [$wakeH, $wakeM] = array_map('intval', explode(':', $wakeTime));

        return ((($wakeH * 60 + $wakeM) - ($bedH * 60 + $bedM)) + 1440) % 1440;
    }
}
