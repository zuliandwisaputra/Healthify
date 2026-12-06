import '../core/api_client.dart';
import '../models/app_notification.dart';

/// Kotak Notifikasi & alamat FCM perangkat (Laravel API, Fase 4).
class NotificationRepository {
  NotificationRepository(this._api);

  final ApiClient _api;

  /// CRUD Read: GET /api/notifications (terbaru dulu, 30 per halaman).
  Future<NotificationPage> fetchNotifications({int? beforeId}) async {
    final data = await _api.get(
      '/notifications',
      query: {'before_id': ?beforeId},
    );
    return NotificationPage.fromJson(data! as Map<String, dynamic>);
  }

  /// CRUD Update: PATCH /api/notifications/{id}/read.
  Future<void> markRead(int id) => _api.patch('/notifications/$id/read');

  /// CRUD Update: PATCH /api/notifications/read-all.
  Future<void> markAllRead() => _api.patch('/notifications/read-all');

  /// CRUD Delete: DELETE /api/notifications/{id}.
  Future<void> delete(int id) => _api.delete('/notifications/$id');

  /// FCM: simpan FID HP ini di server (POST /api/fcm-tokens) agar server
  /// bisa mengirim push notification ke HP ini.
  Future<void> registerDevice(String installationId, {String? deviceName}) =>
      _api.post(
        '/fcm-tokens',
        body: {'token': installationId, 'device_name': ?deviceName},
      );

  /// FCM: hapus FID HP ini di server saat logout (PRD FR-1.5).
  Future<void> unregisterDevice(String installationId) =>
      _api.delete('/fcm-tokens/${Uri.encodeComponent(installationId)}');
}
