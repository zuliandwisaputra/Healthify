<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\MedicationRequest;
use App\Http\Resources\MedicationResource;
use App\Models\Medication;
use App\Services\MedicationScheduler;
use App\Support\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Arr;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Gate;

/**
 * CRUD obat (PRD FR-6.1): nama, dosis, catatan, jam minum (bisa > 1),
 * hari aktif, tanggal mulai/selesai.
 */
class MedicationController extends Controller
{
    public function __construct(private MedicationScheduler $scheduler) {}

    /**
     * GET /api/medications (CRUD: Read).
     */
    public function index(Request $request): JsonResponse
    {
        $medications = $request->user()->medications()
            ->with('times')
            ->orderByDesc('is_active')
            ->orderBy('name')
            ->get();

        return ApiResponse::success(MedicationResource::collection($medications));
    }

    /**
     * POST /api/medications (CRUD: Create).
     */
    public function store(MedicationRequest $request): JsonResponse
    {
        $medication = DB::transaction(function () use ($request) {
            $medication = $request->user()->medications()->create(Arr::except($request->validated(), 'times'));
            $this->saveTimes($medication, $request->validated('times'));

            return $medication;
        });

        $this->scheduler->resyncToday($medication);

        return ApiResponse::success(new MedicationResource($medication->load('times')), 'Obat ditambahkan.', 201);
    }

    /**
     * PUT /api/medications/{id} (CRUD: Update) — jadwal dosis hari ini ikut diperbarui.
     */
    public function update(MedicationRequest $request, Medication $medication): JsonResponse
    {
        Gate::authorize('update', $medication);

        DB::transaction(function () use ($request, $medication) {
            $medication->update(Arr::except($request->validated(), 'times'));
            $medication->times()->delete();
            $this->saveTimes($medication, $request->validated('times'));
        });

        $this->scheduler->resyncToday($medication);

        return ApiResponse::success(new MedicationResource($medication->load('times')), 'Obat diperbarui.');
    }

    /**
     * DELETE /api/medications/{id} (CRUD: Delete) — riwayat dosisnya ikut terhapus.
     */
    public function destroy(Medication $medication): JsonResponse
    {
        Gate::authorize('delete', $medication);

        $medication->delete();

        return ApiResponse::success(null, 'Obat dihapus.');
    }

    /**
     * @param  list<string>  $times  format HH:MM
     */
    private function saveTimes(Medication $medication, array $times): void
    {
        $medication->times()->createMany(
            collect($times)->sort()->values()->map(fn (string $time) => ['time' => $time.':00'])->all(),
        );
    }
}
