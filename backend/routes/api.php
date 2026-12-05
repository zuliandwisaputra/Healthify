<?php

use App\Http\Controllers\Api\AuthController;
use App\Http\Controllers\Api\CaregiverController;
use App\Http\Controllers\Api\ChallengeController;
use App\Http\Controllers\Api\CircleActivityController;
use App\Http\Controllers\Api\CircleController;
use App\Http\Controllers\Api\CircleMemberController;
use App\Http\Controllers\Api\DailyLogController;
use App\Http\Controllers\Api\EmergencyCardController;
use App\Http\Controllers\Api\FcmTokenController;
use App\Http\Controllers\Api\MeController;
use App\Http\Controllers\Api\MedicationController;
use App\Http\Controllers\Api\MedicationLogController;
use App\Http\Controllers\Api\NotificationController;
use App\Http\Controllers\Api\NudgeController;
use App\Http\Controllers\Api\PingController;
use App\Http\Controllers\Api\RealtimeConfigController;
use App\Http\Controllers\Api\SettingsController;
use App\Http\Controllers\Api\StepSyncController;
use App\Http\Controllers\Api\WaterEntryController;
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

    // WebSocket (Fase 5): kunci publik Reverb. Izin channel: POST /api/broadcasting/auth.
    Route::get('/realtime/config', RealtimeConfigController::class)->name('realtime.config');

    Route::get('/me', [MeController::class, 'show'])->name('me.show');
    Route::put('/me', [MeController::class, 'update'])->name('me.update');

    // Pengaturan (target harian, jam bangun, Mode Puasa, privasi).
    Route::get('/settings', [SettingsController::class, 'show'])->name('settings.show');
    Route::put('/settings', [SettingsController::class, 'update'])->name('settings.update');

    // Catatan harian per tanggal (format YYYY-MM-DD).
    Route::get('/daily-logs', [DailyLogController::class, 'index'])->name('daily-logs.index');
    Route::get('/daily-logs/{date}', [DailyLogController::class, 'show'])->name('daily-logs.show');
    Route::put('/daily-logs/{date}', [DailyLogController::class, 'update'])->name('daily-logs.update');
    Route::delete('/daily-logs/{date}', [DailyLogController::class, 'destroy'])->name('daily-logs.destroy');

    // Air & langkah.
    Route::post('/water-entries', [WaterEntryController::class, 'store'])->name('water-entries.store');
    Route::delete('/water-entries/{waterEntry}', [WaterEntryController::class, 'destroy'])->name('water-entries.destroy');
    Route::post('/steps/sync', StepSyncController::class)->name('steps.sync');

    // Obat & dosis hari ini.
    Route::apiResource('medications', MedicationController::class)->except('show');
    Route::get('/medication-logs/today', [MedicationLogController::class, 'today'])->name('medication-logs.today');
    Route::patch('/medication-logs/{medicationLog}', [MedicationLogController::class, 'update'])->name('medication-logs.update');

    // Kartu Darurat.
    Route::get('/emergency-card', [EmergencyCardController::class, 'show'])->name('emergency-card.show');
    Route::put('/emergency-card', [EmergencyCardController::class, 'update'])->name('emergency-card.update');
    Route::delete('/emergency-card', [EmergencyCardController::class, 'destroy'])->name('emergency-card.destroy');

    // Health Circle: buat, gabung lewat kode, anggota (Fase 3).
    Route::post('/circles/join', [CircleMemberController::class, 'join'])
        ->middleware('throttle:circle-join')
        ->name('circles.join');
    Route::apiResource('circles', CircleController::class);
    Route::delete('/circles/{circle}/members/{user}', [CircleMemberController::class, 'destroy'])->name('circles.members.destroy');

    // Pendamping (caregiver).
    Route::post('/circles/{circle}/caregivers', [CaregiverController::class, 'store'])->name('circles.caregivers.store');
    Route::delete('/caregivers/{caregiverLink}', [CaregiverController::class, 'destroy'])->name('caregivers.destroy');
    Route::get('/caregiver/patients/{user}/today', [CaregiverController::class, 'patientToday'])->name('caregiver.patients.today');

    // Feed & colek.
    Route::get('/circles/{circle}/activities', [CircleActivityController::class, 'index'])->name('circles.activities.index');
    Route::post('/circles/{circle}/nudges', [NudgeController::class, 'store'])->name('circles.nudges.store');

    // Tantangan bareng & leaderboard.
    Route::get('/circles/{circle}/challenges', [ChallengeController::class, 'index'])->name('circles.challenges.index');
    Route::apiResource('challenges', ChallengeController::class)->only(['store', 'update', 'destroy']);
    Route::post('/challenges/{challenge}/join', [ChallengeController::class, 'join'])->name('challenges.join');
    Route::delete('/challenges/{challenge}/leave', [ChallengeController::class, 'leave'])->name('challenges.leave');
    Route::get('/challenges/{challenge}/leaderboard', [ChallengeController::class, 'leaderboard'])->name('challenges.leaderboard');

    // Token FCM perangkat (Fase 4): dikirim setelah login, dihapus saat logout.
    Route::post('/fcm-tokens', [FcmTokenController::class, 'store'])->name('fcm-tokens.store');
    Route::delete('/fcm-tokens/{token}', [FcmTokenController::class, 'destroy'])->name('fcm-tokens.destroy');

    // Kotak Notifikasi.
    Route::get('/notifications', [NotificationController::class, 'index'])->name('notifications.index');
    Route::patch('/notifications/read-all', [NotificationController::class, 'readAll'])->name('notifications.read-all');
    Route::patch('/notifications/{notification}/read', [NotificationController::class, 'read'])->name('notifications.read');
    Route::delete('/notifications/{notification}', [NotificationController::class, 'destroy'])->name('notifications.destroy');
});
