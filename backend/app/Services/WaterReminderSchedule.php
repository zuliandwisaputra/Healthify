<?php

namespace App\Services;

use App\Models\DailyLog;
use App\Models\User;
use App\Models\UserSetting;
use App\Models\WaterEntry;
use Carbon\CarbonImmutable;

/**
 * Jadwal pengingat minum air (FCM N3, PRD FR-7.1–7.2).
 * Normal: tiap 2 jam dari jam bangun sampai jam tidur.
 * Mode Puasa: tiap 2 jam dari jam berbuka sampai jam sahur (melewati tengah malam).
 */
class WaterReminderSchedule
{
    /**
     * Slot pengingat yang jatuh tempo pada $now dan belum diproses, atau null.
     */
    public function dueSlot(UserSetting $settings, CarbonImmutable $now): ?CarbonImmutable
    {
        $window = $this->activeWindow($settings, $now);

        if ($window === null) {
            return null;
        }

        $interval = (int) config('healthify.water_reminder_interval_minutes');
        $elapsed = (int) $window['start']->diffInMinutes($now, absolute: true);
        $slot = $window['start']->addMinutes(intdiv($elapsed, $interval) * $interval);

        // Slot yang sudah lama lewat (scheduler sempat mati) tidak dikirim lagi.
        if ($slot->diffInMinutes($now, absolute: true) >= (int) config('healthify.water_reminder_grace_minutes')) {
            return null;
        }

        if ($settings->water_reminded_at !== null && $settings->water_reminded_at->gte($slot)) {
            return null;
        }

        return $slot;
    }

    /**
     * Rentang pengingat yang sedang berjalan pada $now.
     *
     * @return array{start: CarbonImmutable, end: CarbonImmutable}|null
     */
    public function activeWindow(UserSetting $settings, CarbonImmutable $now): ?array
    {
        [$from, $to] = $this->isFasting($settings)
            ? [$settings->iftar_time, $settings->sahur_time]
            : [$settings->wake_start, $settings->wake_end];

        // Rentang bisa dimulai kemarin (mis. berbuka 18.00 → sahur 04.30).
        foreach ([$now->subDay(), $now] as $day) {
            $start = $day->setTimeFromTimeString($from);
            $end = $day->setTimeFromTimeString($to);
            if ($end->lte($start)) {
                $end = $end->addDay();
            }

            if ($now->betweenIncluded($start, $end)) {
                return ['start' => $start, 'end' => $end];
            }
        }

        return null;
    }

    public function isFasting(UserSetting $settings): bool
    {
        return $settings->fasting_enabled && $settings->sahur_time !== null && $settings->iftar_time !== null;
    }

    /**
     * Air yang sudah diminum: hari ini (normal) atau sejak berbuka (Mode Puasa).
     *
     * @param  array{start: CarbonImmutable, end: CarbonImmutable}  $window
     */
    public function drunkMl(User $user, UserSetting $settings, array $window, CarbonImmutable $now): int
    {
        if ($this->isFasting($settings)) {
            return (int) WaterEntry::query()
                ->where('user_id', $user->id)
                ->whereBetween('logged_at', [$window['start'], $now])
                ->sum('amount_ml');
        }

        return (int) DailyLog::query()
            ->where('user_id', $user->id)
            ->where('log_date', $now->toDateString())
            ->value('water_ml');
    }
}
