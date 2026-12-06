<?php

namespace App\Services;

use App\Enums\MedicationStatus;
use App\Models\Medication;
use App\Models\MedicationLog;
use App\Models\User;
use Carbon\CarbonImmutable;
use Carbon\CarbonInterface;

/**
 * Membuat baris medication_logs (dosis terjadwal) dari jadwal obat.
 *
 * Fase 2: dipanggil saat aplikasi meminta dosis hari ini dan saat obat diubah.
 * Fase 4: dipakai juga oleh scheduler harian (pengingat N1 & obat terlewat N2).
 */
class MedicationScheduler
{
    /**
     * Pastikan semua dosis user pada tanggal tersebut sudah ada (idempoten).
     */
    public function ensureLogsForDate(User $user, CarbonInterface $date): void
    {
        $user->medications()
            ->where('is_active', true)
            ->with('times')
            ->get()
            ->filter(fn (Medication $medication) => $medication->isScheduledOn($date))
            ->each(fn (Medication $medication) => $this->createLogs($medication, $date));
    }

    /**
     * Dipanggil setelah obat dibuat/diubah: dosis hari ini yang masih "pending"
     * dibuat ulang mengikuti jadwal terbaru. Dosis yang sudah ditandai tetap.
     */
    public function resyncToday(Medication $medication): void
    {
        $today = CarbonImmutable::today();

        $medication->logs()
            ->where('status', MedicationStatus::Pending)
            ->whereBetween('scheduled_at', [$today->startOfDay(), $today->endOfDay()])
            ->delete();

        $medication->load('times');

        if ($medication->isScheduledOn($today)) {
            $this->createLogs($medication, $today);
        }
    }

    private function createLogs(Medication $medication, CarbonInterface $date): void
    {
        foreach ($medication->times as $time) {
            $scheduledAt = CarbonImmutable::parse($date->toDateString().' '.$time->time);

            // Obat yang baru ditambahkan siang hari tidak membuat dosis pagi
            // yang sudah lewat (agar tidak langsung dianggap terlewat).
            if ($scheduledAt->lt($medication->created_at->startOfMinute())) {
                continue;
            }

            MedicationLog::query()->firstOrCreate(
                ['medication_id' => $medication->id, 'scheduled_at' => $scheduledAt],
                ['user_id' => $medication->user_id, 'status' => MedicationStatus::Pending],
            );
        }
    }
}
