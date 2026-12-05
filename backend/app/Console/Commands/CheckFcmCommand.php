<?php

namespace App\Console\Commands;

use App\Enums\NotificationType;
use App\Models\User;
use App\Services\PushNotifier;
use Illuminate\Console\Attributes\Description;
use Illuminate\Console\Attributes\Signature;
use Illuminate\Console\Command;
use Throwable;

/**
 * Diagnosis push notification: kirim satu notifikasi uji ke semua HP user.
 * Contoh: php artisan healthify:check-fcm email@akun.com
 *
 * Skenario sebenarnya (N1–N6) tetap dikirim otomatis oleh scheduler & event.
 */
#[Signature('healthify:check-fcm {email : Email akun Google yang dipakai login di HP}')]
#[Description('Kirim notifikasi uji ke HP user untuk mengecek FCM (token, kunci server, izin notifikasi)')]
class CheckFcmCommand extends Command
{
    public function handle(PushNotifier $notifier): int
    {
        $user = User::query()->where('email', $this->argument('email'))->first();

        if ($user === null) {
            $this->error('Akun dengan email itu belum pernah login di aplikasi.');

            return self::FAILURE;
        }

        $devices = $user->fcmTokens()->pluck('device_name')->map(fn (?string $name) => $name ?? 'HP tanpa nama');

        if ($devices->isEmpty()) {
            $this->error("{$user->name} belum punya HP terdaftar untuk notifikasi.");
            $this->line('  → Buka aplikasi di HP, login, lalu izinkan notifikasi. Token dikirim otomatis setelah login.');

            return self::FAILURE;
        }

        $this->info("Mengirim notifikasi uji ke {$devices->count()} perangkat: {$devices->implode(', ')}");

        $notification = $notifier->store(
            $user,
            NotificationType::Test,
            'Notifikasi uji Healthify',
            'Kalau pesan ini muncul, push notification sudah berjalan.',
            '/home/notifications',
        );

        try {
            $result = $notifier->deliver($user, $notification);
        } catch (Throwable $e) {
            $this->error('Firebase menolak permintaan: '.$e->getMessage());
            $this->line('  → Jalankan php artisan healthify:check-firebase untuk mengecek kunci server & jam laptop.');

            return self::FAILURE;
        }

        foreach ($result->errors as $error) {
            $this->line("  <fg=red>✗</> {$error}");
        }

        if ($result->deadTokens !== []) {
            $this->warn(count($result->deadTokens).' token sudah tidak berlaku dan dihapus (HP logout/aplikasi dihapus).');
        }

        if ($result->delivered === 0) {
            $this->error('Tidak ada HP yang menerima. Login ulang di aplikasi agar token baru terkirim.');

            return self::FAILURE;
        }

        $this->info("✓ Diterima Firebase untuk {$result->delivered} perangkat. Cek HP (juga Kotak Notifikasi di aplikasi).");

        return self::SUCCESS;
    }
}
