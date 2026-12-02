<?php

use App\Http\Controllers\Api\AuthController;
use App\Http\Controllers\Api\MeController;
use App\Http\Controllers\Api\PingController;
use Illuminate\Support\Facades\Route;

/*
| Semua rute di file ini otomatis berawalan /api.
| Daftar endpoint lengkap: docs/PRD.md bagian 7.
*/

// Cek koneksi (tanpa login).
Route::get('/ping', PingController::class)->name('ping');

// Login Google → token Sanctum (tanpa login, dibatasi 10x per menit per IP).
Route::post('/auth/firebase', [AuthController::class, 'firebase'])
    ->middleware('throttle:auth')
    ->name('auth.firebase');

// Semua rute di bawah ini wajib header Authorization: Bearer <token Sanctum>.
Route::middleware('auth:sanctum')->group(function () {
    Route::post('/auth/logout', [AuthController::class, 'logout'])->name('auth.logout');

    Route::get('/me', [MeController::class, 'show'])->name('me.show');
    Route::put('/me', [MeController::class, 'update'])->name('me.update');
});
