<?php

use App\Http\Controllers\Api\PingController;
use Illuminate\Support\Facades\Route;

/*
| Semua rute di file ini otomatis berawalan /api.
| Daftar endpoint lengkap: docs/PRD.md bagian 7.
*/

// Fase 0: cek koneksi (tanpa login).
Route::get('/ping', PingController::class)->name('ping');
