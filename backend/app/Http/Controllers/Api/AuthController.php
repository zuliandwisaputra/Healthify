<?php

namespace App\Http\Controllers\Api;

use App\Contracts\FirebaseTokenVerifier;
use App\Exceptions\InvalidFirebaseTokenException;
use App\Http\Controllers\Controller;
use App\Http\Requests\FirebaseLoginRequest;
use App\Http\Resources\UserResource;
use App\Models\User;
use App\Support\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Str;

class AuthController extends Controller
{
    /**
     * POST /api/auth/firebase
     *
     * Google Sign-In: aplikasi mengirim Firebase ID token → server memverifikasi
     * → membuat/memperbarui user (upsert) → mengembalikan token Sanctum.
     */
    public function firebase(FirebaseLoginRequest $request, FirebaseTokenVerifier $verifier): JsonResponse
    {
        $identity = $verifier->verify($request->validated('id_token'));

        if ($identity->email === null) {
            throw new InvalidFirebaseTokenException('Akun Google ini tidak memiliki email.');
        }

        // Cari user berdasarkan UID Firebase; jika belum ada, sambungkan lewat email
        // (hanya jika email sudah diverifikasi Google, agar akun tidak bisa diambil alih).
        $user = User::query()->where('firebase_uid', $identity->uid)->first()
            ?? ($identity->emailVerified ? User::query()->where('email', $identity->email)->first() : null)
            ?? new User;

        if (! $user->exists && User::query()->where('email', $identity->email)->exists()) {
            throw new InvalidFirebaseTokenException('Email akun Google ini belum terverifikasi.');
        }

        $isNewUser = ! $user->exists;

        $user->fill([
            'firebase_uid' => $identity->uid,
            'email' => $identity->email,
            'avatar_url' => $identity->avatarUrl ?? $user->avatar_url,
        ]);

        // Nama dari Google hanya dipakai saat daftar; setelah itu user bisa mengubahnya sendiri.
        if ($isNewUser) {
            $user->name = $identity->name ?: Str::before($identity->email, '@');
        }

        $user->save();

        // Token Sanctum untuk header Authorization: Bearer ... di aplikasi.
        $token = $user->createToken($request->validated('device_name') ?? 'android')->plainTextToken;

        return ApiResponse::success([
            'token' => $token,
            'is_new_user' => $isNewUser,
            'user' => new UserResource($user),
        ], 'Login berhasil.', $isNewUser ? 201 : 200);
    }

    /**
     * POST /api/auth/logout — mencabut token Sanctum perangkat ini saja.
     */
    public function logout(Request $request): JsonResponse
    {
        $request->user()->currentAccessToken()->delete();

        return ApiResponse::success(null, 'Logout berhasil.');
    }
}
