<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Resources\AppNotificationResource;
use App\Models\AppNotification;
use App\Support\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Gate;

/**
 * Kotak Notifikasi (S15, PRD FR-9.3): riwayat push notification dari server.
 */
class NotificationController extends Controller
{
    /**
     * GET /api/notifications?before_id=&limit= (CRUD: Read) — terbaru dulu,
     * plus jumlah yang belum dibaca untuk badge lonceng di Beranda.
     */
    public function index(Request $request): JsonResponse
    {
        $user = $request->user();
        $limit = max(1, min(50, $request->integer('limit', 30)));

        $notifications = $user->appNotifications()
            ->when($request->integer('before_id') > 0, fn ($query) => $query->where('id', '<', $request->integer('before_id')))
            ->orderByDesc('id')
            ->limit($limit)
            ->get();

        return ApiResponse::success([
            'items' => AppNotificationResource::collection($notifications),
            'unread_count' => $user->appNotifications()->whereNull('read_at')->count(),
            // Untuk memuat halaman berikutnya (null = sudah habis).
            'next_before_id' => $notifications->count() === $limit ? $notifications->last()->id : null,
        ]);
    }

    /**
     * PATCH /api/notifications/{id}/read (CRUD: Update) — tandai sudah dibaca.
     */
    public function read(AppNotification $notification): JsonResponse
    {
        Gate::authorize('update', $notification);

        if ($notification->read_at === null) {
            $notification->update(['read_at' => now()]);
        }

        return ApiResponse::success(new AppNotificationResource($notification), 'Notifikasi ditandai dibaca.');
    }

    /**
     * PATCH /api/notifications/read-all (CRUD: Update) — tombol "Tandai semua dibaca".
     */
    public function readAll(Request $request): JsonResponse
    {
        $updated = $request->user()->appNotifications()
            ->whereNull('read_at')
            ->update(['read_at' => now()]);

        return ApiResponse::success(['updated' => $updated, 'unread_count' => 0], 'Semua notifikasi ditandai dibaca.');
    }

    /**
     * DELETE /api/notifications/{id} (CRUD: Delete).
     */
    public function destroy(AppNotification $notification): JsonResponse
    {
        Gate::authorize('delete', $notification);

        $notification->delete();

        return ApiResponse::success(null, 'Notifikasi dihapus.');
    }
}
