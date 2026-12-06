<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\UpdateSettingsRequest;
use App\Http\Resources\UserSettingResource;
use App\Support\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

/**
 * Pengaturan user (tabel user_settings, 1 baris per user).
 */
class SettingsController extends Controller
{
    /**
     * GET /api/settings (CRUD: Read) — dibuat dengan nilai default jika belum ada.
     */
    public function show(Request $request): JsonResponse
    {
        return ApiResponse::success(new UserSettingResource($request->user()->settingsOrDefault()));
    }

    /**
     * PUT /api/settings (CRUD: Update) — target harian dari aplikasi disinkron ke sini.
     */
    public function update(UpdateSettingsRequest $request): JsonResponse
    {
        $settings = $request->user()->settingsOrDefault();
        $settings->update($request->validated());

        return ApiResponse::success(new UserSettingResource($settings), 'Pengaturan disimpan.');
    }
}
