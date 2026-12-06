<?php

namespace App\Console\Commands;

use App\Enums\MedicationStatus;
use App\Enums\NotificationType;
use App\Events\MedicationStatusChanged;
use App\Models\CaregiverLink;
use App\Models\MedicationLog;
use App\Models\User;
use App\Services\MedicationScheduler;
use App\Services\PushNotifier;
use Carbon\CarbonImmutable;
use Illuminate\Console\Attributes\Description;
use Illuminate\Console\Attributes\Signature;
use Illuminate\Console\Command;
use Illuminate\Support\Collection;

/**
 * FCM N2 (terjadwal tiap menit): dosis yang masih "pending" 30 menit setelah
 * jadwal diubah menjadi "missed", lalu semua pendamping user itu diberi tahu
 * (PRD FR-6.4). Tap notifikasi membuka layar Pantau Pendamping.
 *
 * Dosis hari ini milik user yang punya pendamping dibuat di sini juga, agar
 * pendamping tetap diberi tahu walau aplikasi user itu belum dibuka hari ini.
 */
#[Signature('healthify:flag-missed-doses')]
#[Description('N2: tandai dosis obat terlewat dan beri tahu pendamping')]
class FlagMissedDosesCommand extends Command
{
    public function handle(PushNotifier $notifier, MedicationScheduler $scheduler): int
    {
        $now = CarbonImmutable::now();
        $minutes = (int) config('healthify.medication_missed_after_minutes');

        User::query()
            ->whereIn('id', CaregiverLink::query()->select('patient_id'))
            ->whereHas('medications', fn ($query) => $query->where('is_active', true))
            ->chunkById(100, function (Collection $patients) use ($scheduler, $now): void {
                foreach ($patients as $patient) {
                    $scheduler->ensureLogsForDate($patient, $now->startOfDay());
                }
            });

        $missed = MedicationLog::query()
            ->with('user')
            ->where('status', MedicationStatus::Pending)
            ->where('scheduled_at', '<=', $now->subMinutes($minutes))
            ->orderBy('scheduled_at')
            ->get();

        if ($missed->isEmpty()) {
            $this->info('Tidak ada dosis terlewat.');

            return self::SUCCESS;
        }

        // CRUD Update: status dosis → missed.
        MedicationLog::query()->whereIn('id', $missed->modelKeys())->update(['status' => MedicationStatus::Missed]);

        // WebSocket: dosis hari ini yang terlewat langsung berubah di layar
        // Pantau Pendamping (S12) dan di HP pemilik obat.
        foreach ($missed as $log) {
            if ($log->scheduled_at->isSameDay($now)) {
                MedicationStatusChanged::dispatch($log->setAttribute('status', MedicationStatus::Missed));
            }
        }

        // Pendamping hanya diberi tahu untuk dosis hari ini (bukan sisa hari lalu
        // saat scheduler baru dinyalakan lagi).
        $groups = $missed
            ->filter(fn (MedicationLog $log) => $log->scheduled_at->isSameDay($now) && $log->caregiver_notified_at === null)
            ->groupBy(fn (MedicationLog $log) => $log->user_id.'|'.$log->scheduled_at->format('H:i'));

        foreach ($groups as $logs) {
            $this->notifyCaregivers($notifier, $logs, $minutes);
        }

        $this->info("Dosis terlewat: {$missed->count()}");

        return self::SUCCESS;
    }

    /**
     * @param  Collection<int, MedicationLog>  $logs  dosis user yang sama di jam yang sama
     */
    private function notifyCaregivers(PushNotifier $notifier, Collection $logs, int $minutes): void
    {
        $patient = $logs->first()->user;
        $caregivers = User::query()
            ->whereIn('id', CaregiverLink::query()->where('patient_id', $patient->id)->select('caregiver_id'))
            ->get();

        if ($caregivers->isEmpty()) {
            return;
        }

        $notifier->send(
            $caregivers,
            NotificationType::MedicationMissed,
            "{$patient->name} belum minum obat",
            'Dosis jadwal '.$logs->first()->scheduled_at->format('H.i')." belum ditandai setelah {$minutes} menit. Ketuk untuk memantau.",
            "/circle/caregiver/{$patient->id}",
            $patient->id,
        );

        MedicationLog::query()->whereIn('id', $logs->modelKeys())->update(['caregiver_notified_at' => now()]);
    }
}
