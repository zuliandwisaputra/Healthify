<?php

namespace App\Console\Commands;

use App\Enums\MedicationStatus;
use App\Enums\NotificationType;
use App\Models\MedicationLog;
use App\Models\User;
use App\Services\MedicationScheduler;
use App\Services\PushNotifier;
use Carbon\CarbonImmutable;
use Carbon\CarbonInterface;
use Illuminate\Console\Attributes\Description;
use Illuminate\Console\Attributes\Signature;
use Illuminate\Console\Command;
use Illuminate\Support\Collection;

/**
 * FCM N1 (terjadwal tiap menit): pengingat minum obat tepat di jam jadwal
 * (PRD FR-6.2). Dosis di jam yang sama digabung jadi satu notifikasi, dan isi
 * notifikasi tidak menyebut nama obat (PRD bagian 9).
 */
#[Signature('healthify:remind-medications')]
#[Description('N1: kirim pengingat minum obat untuk dosis yang jatuh tempo')]
class RemindMedicationsCommand extends Command
{
    public function handle(MedicationScheduler $scheduler, PushNotifier $notifier): int
    {
        $now = CarbonImmutable::now();

        // Hanya user dengan HP terdaftar & obat aktif; dosis hari ini dibuat
        // dulu (idempoten) karena aplikasi belum tentu dibuka hari ini.
        $users = User::query()
            ->whereHas('fcmTokens')
            ->whereHas('medications', fn ($query) => $query->where('is_active', true))
            ->get()
            ->keyBy('id');

        foreach ($users as $user) {
            $scheduler->ensureLogsForDate($user, $now->startOfDay());
        }

        // Dosis yang sudah jatuh tempo tapi belum diingatkan. Dosis yang sudah
        // lewat batas "terlewat" diurus healthify:flag-missed-doses (N2).
        $due = MedicationLog::query()
            ->whereIn('user_id', $users->keys())
            ->where('status', MedicationStatus::Pending)
            ->whereNull('reminded_at')
            ->whereBetween('scheduled_at', [
                $now->subMinutes((int) config('healthify.medication_missed_after_minutes')),
                $now,
            ])
            ->orderBy('scheduled_at')
            ->get();

        $groups = $due->groupBy(fn (MedicationLog $log) => $log->user_id.'|'.$log->scheduled_at->format('H:i'));

        foreach ($groups as $logs) {
            $this->remind($notifier, $users[$logs->first()->user_id], $logs);
        }

        $this->info("Pengingat obat terkirim: {$groups->count()}");

        return self::SUCCESS;
    }

    /**
     * @param  Collection<int, MedicationLog>  $logs  dosis user yang sama di jam yang sama
     */
    private function remind(PushNotifier $notifier, User $user, Collection $logs): void
    {
        $time = $logs->first()->scheduled_at;
        $count = $logs->count();
        $schedule = 'jadwal '.$time->format('H.i');

        $notifier->send(
            $user,
            NotificationType::MedicationReminder,
            'Waktunya minum obat '.$this->partOfDay($time),
            ($count > 1 ? "{$count} dosis {$schedule}" : ucfirst($schedule)).'. Ketuk untuk menandai sudah diminum.',
            '/medication',
            $logs->first()->id,
        );

        MedicationLog::query()->whereIn('id', $logs->modelKeys())->update(['reminded_at' => now()]);
    }

    private function partOfDay(CarbonInterface $time): string
    {
        return match (true) {
            $time->hour >= 4 && $time->hour < 11 => 'pagi',
            $time->hour >= 11 && $time->hour < 15 => 'siang',
            $time->hour >= 15 && $time->hour < 18 => 'sore',
            default => 'malam',
        };
    }
}
