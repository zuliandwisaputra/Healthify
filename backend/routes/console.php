<?php

use App\Models\AppNotification;
use Illuminate\Foundation\Inspiring;
use Illuminate\Support\Facades\Artisan;
use Illuminate\Support\Facades\Schedule;

Artisan::command('inspire', function () {
    $this->comment(Inspiring::quote());
})->purpose('Display an inspiring quote');

/*
| Jadwal push notification FCM (Fase 4, PRD bagian 8).
| Jalankan di laptop: php artisan schedule:work (biarkan terminal terbuka).
*/

// N1: pengingat minum obat tepat di jam jadwal.
Schedule::command('healthify:remind-medications')->everyMinute()->withoutOverlapping(5);

// N2: dosis belum ditandai 30 menit → missed + beri tahu pendamping.
Schedule::command('healthify:flag-missed-doses')->everyMinute()->withoutOverlapping(5);

// N3: pengingat minum air tiap 2 jam (jam bangun / Mode Puasa).
Schedule::command('healthify:remind-water')->everyMinute()->withoutOverlapping(5);

// Kotak Notifikasi: hapus notifikasi lebih dari 30 hari.
Schedule::command('model:prune', ['--model' => [AppNotification::class]])->dailyAt('03:15');
