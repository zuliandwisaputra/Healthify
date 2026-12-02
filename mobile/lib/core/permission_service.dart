import 'package:permission_handler/permission_handler.dart';

/// Izin yang diminta saat onboarding langkah 3 (PRD FR-1.4).
enum AppPermission {
  /// Push notification pengingat obat & colek (Android 13+).
  notification,

  /// Sensor langkah (pedometer, Fase 2).
  activityRecognition,
}

/// Pembungkus permission_handler agar layar bisa diuji dengan versi palsu.
class PermissionService {
  const PermissionService();

  Future<bool> isGranted(AppPermission permission) => _of(permission).isGranted;

  /// Minta izin ke user. Mengembalikan `true` jika diizinkan.
  Future<bool> request(AppPermission permission) async =>
      (await _of(permission).request()).isGranted;

  /// Buka pengaturan aplikasi jika user pernah menolak permanen.
  Future<bool> openSettings() => openAppSettings();

  Permission _of(AppPermission permission) => switch (permission) {
    AppPermission.notification => Permission.notification,
    AppPermission.activityRecognition => Permission.activityRecognition,
  };
}
