<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\StoreCaregiverRequest;
use App\Http\Resources\MedicationLogResource;
use App\Models\CaregiverLink;
use App\Models\Circle;
use App\Models\User;
use App\Services\CircleOverview;
use App\Services\MedicationScheduler;
use App\Support\ApiResponse;
use Carbon\CarbonImmutable;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Gate;
use Illuminate\Validation\ValidationException;

/**
 * Mode Pendamping (PRD FR-4.2, FR-6.5): tetapkan/cabut pendamping dan
 * lihat status obat hari ini milik orang yang didampingi.
 */
class CaregiverController extends Controller
{
    public function __construct(
        private CircleOverview $overview,
        private MedicationScheduler $scheduler,
    ) {}

    /**
     * POST /api/circles/{id}/caregivers {caregiver_id, patient_id} (CRUD: Create).
     */
    public function store(StoreCaregiverRequest $request, Circle $circle): JsonResponse
    {
        $caregiverId = (int) $request->validated('caregiver_id');
        $patientId = (int) $request->validated('patient_id');

        Gate::authorize('assignCaregiver', [$circle, $patientId]);

        if (! $circle->hasMember($caregiverId) || ! $circle->hasMember($patientId)) {
            throw ValidationException::withMessages([
                'caregiver_id' => 'Pendamping dan yang didampingi harus anggota circle ini.',
            ]);
        }

        $link = $circle->caregiverLinks()->firstOrCreate([
            'caregiver_id' => $caregiverId,
            'patient_id' => $patientId,
        ]);

        return ApiResponse::success(
            $this->overview->build($circle->fresh(), $request->user()),
            $link->wasRecentlyCreated ? 'Pendamping ditetapkan.' : 'Pendamping sudah ditetapkan sebelumnya.',
            $link->wasRecentlyCreated ? 201 : 200,
        );
    }

    /**
     * DELETE /api/caregivers/{id} (CRUD: Delete).
     */
    public function destroy(CaregiverLink $caregiverLink): JsonResponse
    {
        Gate::authorize('delete', $caregiverLink);

        $caregiverLink->delete();

        return ApiResponse::success(null, 'Pendamping dicabut.');
    }

    /**
     * GET /api/caregiver/patients/{userId}/today (CRUD: Read) — layar S12.
     * Hanya pendamping orang tersebut yang boleh melihat (lainnya → 404).
     */
    public function patientToday(Request $request, User $user): JsonResponse
    {
        $isCaregiver = CaregiverLink::query()
            ->where('caregiver_id', $request->user()->id)
            ->where('patient_id', $user->id)
            ->exists();

        if (! $isCaregiver) {
            return ApiResponse::error('Data tidak ditemukan.', 404);
        }

        $today = CarbonImmutable::today();
        $this->scheduler->ensureLogsForDate($user, $today);

        $doses = $user->medicationLogs()
            ->whereBetween('scheduled_at', [$today->startOfDay(), $today->endOfDay()])
            ->with('medication')
            ->orderBy('scheduled_at')
            ->get();

        return ApiResponse::success([
            'patient' => [
                'id' => $user->id,
                'name' => $user->name,
                'avatar_url' => $user->avatar_url,
            ],
            'date' => $today->toDateString(),
            'doses' => MedicationLogResource::collection($doses),
        ]);
    }
}
