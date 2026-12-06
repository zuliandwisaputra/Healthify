<?php

namespace App\Services;

use App\Contracts\PushGateway;
use App\Enums\NotificationType;
use App\Models\AppNotification;
use App\Models\FcmToken;
use App\Models\User;
use App\Services\Push\PushMessage;
use App\Services\Push\PushResult;
use Illuminate\Support\Facades\Log;
use Throwable;

/**
 * FCM (sisi server): semua push notification Healthify lewat sini.
 * Alurnya: simpan ke app_notifications (Kotak Notifikasi) → kirim FCM ke semua
 * HP penerima → hapus token yang sudah tidak valid (PRD bagian 8).
 */
class PushNotifier
{
    public function __construct(private PushGateway $gateway) {}

    /**
     * Kirim notifikasi ke satu atau beberapa user. Gagal kirim FCM hanya
     * dicatat di log, tidak menggagalkan aksi pemicunya (mis. colek).
     *
     * @param  User|iterable<User>  $recipients
     * @param  string  $route  rute go_router yang dibuka saat notifikasi diketuk
     * @param  int|null  $targetId  id data terkait (circle, tantangan, user, dosis)
     * @return list<AppNotification>
     */
    public function send(
        User|iterable $recipients,
        NotificationType $type,
        string $title,
        string $body,
        string $route,
        ?int $targetId = null,
    ): array {
        $users = collect($recipients instanceof User ? [$recipients] : $recipients)->unique('id');

        $saved = [];
        foreach ($users as $user) {
            $notification = $this->store($user, $type, $title, $body, $route, $targetId);

            try {
                $this->deliver($user, $notification);
            } catch (Throwable $e) {
                Log::warning('Push FCM gagal dikirim', ['user_id' => $user->id, 'error' => $e->getMessage()]);
            }

            $saved[] = $notification;
        }

        return $saved;
    }

    /**
     * CRUD Create: simpan notifikasi ke Kotak Notifikasi (tabel app_notifications).
     */
    public function store(User $user, NotificationType $type, string $title, string $body, string $route, ?int $targetId = null): AppNotification
    {
        return $user->appNotifications()->create([
            'type' => $type->value,
            'title' => $title,
            'body' => $body,
            'data' => ['route' => $route, 'id' => $targetId],
        ]);
    }

    /**
     * Kirim notifikasi yang sudah tersimpan ke semua HP user.
     * Exception dari Firebase diteruskan (dipakai healthify:check-fcm).
     */
    public function deliver(User $user, AppNotification $notification): PushResult
    {
        $tokens = $user->fcmTokens()->pluck('token')->all();

        if ($tokens === []) {
            return new PushResult(delivered: 0);
        }

        $type = NotificationType::from($notification->type);
        $result = $this->gateway->send($tokens, new PushMessage(
            title: $notification->title,
            body: $notification->body,
            // Data FCM (semua string): dibaca FcmService di aplikasi untuk deep link.
            data: [
                'type' => $type->value,
                'route' => (string) ($notification->data['route'] ?? '/home'),
                'id' => (string) ($notification->data['id'] ?? ''),
                'notification_id' => (string) $notification->id,
            ],
            androidChannel: $type->androidChannel(),
        ));

        // Token HP yang sudah logout/uninstall dihapus otomatis.
        if ($result->deadTokens !== []) {
            FcmToken::query()->whereIn('token', $result->deadTokens)->delete();
        }

        return $result;
    }
}
