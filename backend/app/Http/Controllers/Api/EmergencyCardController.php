<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\UpdateEmergencyCardRequest;
use App\Http\Resources\EmergencyCardResource;
use App\Support\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

/**
 * Kartu Darurat (PRD M8). Hanya pemilik yang bisa mengakses; tidak pernah
 * dibagikan ke circle.
 */
class EmergencyCardController extends Controller
{
    /**
     * GET /api/emergency-card (CRUD: Read) — `data: null` jika belum dibuat.
     */
    public function show(Request $request): JsonResponse
    {
        $card = $request->user()->emergencyCard;

        return ApiResponse::success($card ? new EmergencyCardResource($card) : null);
    }

    /**
     * PUT /api/emergency-card (CRUD: Create/Update).
     */
    public function update(UpdateEmergencyCardRequest $request): JsonResponse
    {
        $card = $request->user()->emergencyCard()->updateOrCreate([], $request->validated());

        return ApiResponse::success(new EmergencyCardResource($card), 'Kartu Darurat disimpan.');
    }

    /**
     * DELETE /api/emergency-card (CRUD: Delete).
     */
    public function destroy(Request $request): JsonResponse
    {
        if ($request->user()->emergencyCard()->delete() === 0) {
            return ApiResponse::error('Data tidak ditemukan.', 404);
        }

        return ApiResponse::success(null, 'Kartu Darurat dihapus.');
    }
}
