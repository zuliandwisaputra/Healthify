<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\UpdateProfileRequest;
use App\Http\Resources\UserResource;
use App\Support\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

/**
 * Profil user yang sedang login. Tidak ada ID di URL, jadi user tidak bisa
 * membaca/mengubah data user lain (PRD bagian 9).
 */
class MeController extends Controller
{
    /**
     * GET /api/me (CRUD: Read).
     */
    public function show(Request $request): JsonResponse
    {
        return ApiResponse::success(new UserResource($request->user()));
    }

    /**
     * PUT /api/me (CRUD: Update) — ubah profil & data dasar onboarding.
     */
    public function update(UpdateProfileRequest $request): JsonResponse
    {
        $user = $request->user();
        $user->update($request->validated());

        return ApiResponse::success(new UserResource($user), 'Profil diperbarui.');
    }
}
