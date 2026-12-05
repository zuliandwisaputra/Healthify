<?php

namespace App\Console\Commands;

use App\Enums\NotificationType;
use App\Models\User;
use App\Services\PushNotifier;
use App\Services\WaterReminderSchedule;
use Carbon\CarbonImmutable;
use Illuminate\Console\Attributes\Description;
use Illuminate\Console\Attributes\Signature;
use Illuminate\Console\Command;
use Illuminate\Support\Collection;

/**
 * FCM N3 (terjadwal tiap menit): pengingat minum air tiap 2 jam di jam bangun,
 * atau di rentang berbuka–sahur saat Mode Puasa. Dilewati jika target air
 * sudah tercapai. Hanya untuk user yang punya HP terdaftar.
 */
#[Signature('healthify:remind-water')]
#[Description('N3: kirim pengingat minum air (jam bangun / Mode Puasa)')]
class RemindWaterCommand extends Command
{
    public function handle(WaterReminderSchedule $schedule, PushNotifier $notifier): int
    {
        $now = CarbonImmutable::now();
        $sent = 0;

        User::query()
            ->whereHas('fcmTokens')
            ->with('settings')
            ->chunkById(100, function (Collection $users) use ($schedule, $notifier, $now, &$sent) {
                foreach ($users as $user) {
                    $settings = $user->settings ?? $user->settingsOrDefault();

                    if ($schedule->dueSlot($settings, $now) === null) {
                        continue;
                    }

                    // Slot ini dianggap sudah diproses (dikirim atau dilewati).
                    $settings->forceFill(['water_reminded_at' => $now])->save();

                    $window = $schedule->activeWindow($settings, $now);
                    $drunk = $schedule->drunkMl($user, $settings, $window, $now);
                    $goal = $settings->water_goal_ml;

                    if ($drunk >= $goal) {
                        continue;
                    }

                    $progress = $this->ml($drunk).' dari '.$this->ml($goal).' ml';
                    [$title, $body] = $schedule->isFasting($settings)
                        ? ['Cicil minum air sebelum sahur', "Sejak berbuka baru {$progress}. Yuk minum segelas sekarang."]
                        : ['Sudah minum air?', "Hari ini baru {$progress}. Yuk minum segelas sekarang."];

                    $notifier->send($user, NotificationType::WaterReminder, $title, $body, '/log');
                    $sent++;
                }
            });

        $this->info("Pengingat minum air terkirim: {$sent}");

        return self::SUCCESS;
    }

    private function ml(int $value): string
    {
        return number_format($value, 0, ',', '.');
    }
}
