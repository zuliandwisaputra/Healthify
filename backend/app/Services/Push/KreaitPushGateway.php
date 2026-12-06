<?php

namespace App\Services\Push;

use App\Contracts\PushGateway;
use Closure;
use Illuminate\Support\Facades\Log;
use Kreait\Firebase\Contract\Messaging;
use Kreait\Firebase\Messaging\AndroidConfig;
use Kreait\Firebase\Messaging\CloudMessage;
use Kreait\Firebase\Messaging\Notification;
use Kreait\Firebase\Messaging\RawMessageFromArray;
use Kreait\Firebase\Messaging\SendReport;

/**
 * FCM (sisi server): mengirim push notification lewat FCM HTTP v1 memakai
 * kreait/laravel-firebase dan file service account yang sama dengan login.
 *
 * Target pesan memakai field "fid" (Firebase Installation ID) karena field
 * "token" sudah deprecated di FCM HTTP v1. Aplikasi mendapat FID dari
 * FirebaseMessaging.register() / onRegistered lalu menyimpannya di fcm_tokens.
 *
 * Klien Firebase baru dibuat saat benar-benar mengirim: jika service account
 * belum terpasang, error-nya ditangkap PushNotifier (dicatat di log) dan aksi
 * pemicunya (colek, gabung circle, dll.) tetap berhasil.
 */
class KreaitPushGateway implements PushGateway
{
    /**
     * @param  Messaging|Closure(): Messaging  $messaging
     */
    public function __construct(private Messaging|Closure $messaging) {}

    public function send(array $tokens, PushMessage $message): PushResult
    {
        // Pesan FCM = notification (judul, isi) + data (type, route, id).
        // Saat aplikasi di latar/tertutup, Android menampilkannya otomatis.
        $payload = CloudMessage::new()
            ->withNotification(Notification::create($message->title, $message->body))
            ->withData($message->data)
            ->withAndroidConfig(AndroidConfig::fromArray([
                'priority' => 'high',
                'notification' => [
                    'channel_id' => $message->androidChannel,
                    'icon' => 'ic_stat_healthify',
                    'color' => '#1F5C46',
                ],
            ]))
            ->jsonSerialize();

        // Satu pesan per HP (target fid), dikirim bersamaan dalam satu batch.
        $messages = array_map(
            fn (string $fid) => new RawMessageFromArray([...$payload, 'fid' => $fid]),
            $tokens,
        );
        $reports = $this->messaging()->sendAll($messages)->getItems();

        $delivered = 0;
        $dead = [];
        $errors = [];
        // Urutan laporan sama dengan urutan pesan, jadi indeks = HP yang sama.
        foreach ($reports as $index => $report) {
            if ($report->isSuccess()) {
                $delivered++;
            } elseif ($this->isDeadTarget($report)) {
                $dead[] = $tokens[$index];
            } else {
                $errors[] = $report->error()?->getMessage() ?? 'Alasan tidak diketahui';
                Log::warning('Push FCM gagal', ['error' => end($errors)]);
            }
        }

        // FID yang sudah tidak terdaftar (logout/uninstall) dikembalikan untuk dihapus.
        return new PushResult(delivered: $delivered, deadTokens: $dead, errors: $errors);
    }

    private function isDeadTarget(SendReport $report): bool
    {
        if ($report->messageWasSentToUnknownToken() || $report->messageTargetWasInvalid()) {
            return true;
        }

        $error = (string) $report->error()?->getMessage();

        return preg_match('/(invalid|not.+valid).+(fid|installation)/i', $error) === 1;
    }

    private function messaging(): Messaging
    {
        if ($this->messaging instanceof Closure) {
            $this->messaging = ($this->messaging)();
        }

        return $this->messaging;
    }
}
