<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\StoreFcmTokenRequest;
use App\Models\FcmToken;
use App\Support\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

/**
 * FCM: alamat perangkat (tabel fcm_tokens). Isinya Firebase Installation ID
 * (FID) dari FirebaseMessaging.register() / onRegistered — pengganti token
 * FCM lama yang sudah deprecated. Aplikasi mengirimnya setelah login dan saat
 * FID berubah, lalu menghapusnya saat logout (PRD FR-1.5).
 */
class FcmTokenController extends Controller
{
    /**
     * POST /api/fcm-tokens (CRUD: Create) — simpan token HP ini. Jika token
     * sudah ada (HP yang sama dipakai akun lain), pemiliknya dipindahkan.
     */
    public function store(StoreFcmTokenRequest $request): JsonResponse
    {
        $fcmToken = FcmToken::query()->firstOrNew(['token' => $request->validated('token')]);
        $fcmToken->user()->associate($request->user());
        $fcmToken->device_name = $request->validated('device_name');
        $fcmToken->save();

        return ApiResponse::success(
            ['id' => $fcmToken->id, 'device_name' => $fcmToken->device_name],
            'Perangkat terdaftar untuk notifikasi.',
            $fcmToken->wasRecentlyCreated ? 201 : 200,
        );
    }

    /**
     * DELETE /api/fcm-tokens/{token} (CRUD: Delete) — dipanggil saat logout.
     * Token milik user lain dianggap tidak ada (404).
     */
    public function destroy(Request $request, string $token): JsonResponse
    {
        $deleted = $request->user()->fcmTokens()->where('token', $token)->delete();

        if ($deleted === 0) {
            return ApiResponse::error('Token perangkat tidak ditemukan.', 404);
        }

        return ApiResponse::success(null, 'Perangkat tidak akan menerima notifikasi lagi.');
    }
}
