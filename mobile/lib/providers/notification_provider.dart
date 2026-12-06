import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/api_client.dart';
import '../core/fcm_service.dart';
import '../core/load_state.dart';
import '../models/app_notification.dart';
import '../repositories/notification_repo.dart';
import 'auth_provider.dart';

/// Provider (ChangeNotifier) #6 — Kotak Notifikasi, badge belum dibaca, dan
/// alamat FCM (FID) HP ini (PRD bagian 6).
///
/// - Setelah login: daftarkan HP ke FCM lalu kirim FID ke server.
/// - Pesan masuk saat aplikasi terbuka: kotak & badge dimuat ulang.
/// - Notifikasi diketuk: ditandai dibaca, rutenya disimpan di [pendingRoute],
///   lalu HomeShell membukanya dengan go_router (deep link).
class NotificationProvider extends ChangeNotifier {
  NotificationProvider({required this._repository, required this._push}) {
    _subscriptions = [
      _push.onRegistered.listen(_sendInstallationId),
      _push.onForegroundMessage.listen((_) => refresh()),
      _push.onOpened.listen(openMessage),
    ];
  }

  final NotificationRepository _repository;
  final PushService _push;
  late final List<StreamSubscription<Object>> _subscriptions;

  int? _userId;
  bool _hookedToLogout = false;
  bool _deviceUnregistered = false;
  bool _disposed = false;

  List<AppNotification> _items = const [];
  int _unreadCount = 0;
  LoadState _state = LoadState.idle;
  String? _errorMessage;
  int? _nextBeforeId;
  bool _loadingMore = false;

  /// FID yang sudah tersimpan di server untuk user ini.
  String? _sentInstallationId;
  String? _pendingRoute;

  /// Item yang digeser (hapus) tetapi masih bisa diurungkan: id → (item, posisi).
  final Map<int, (AppNotification, int)> _hidden = {};

  List<AppNotification> get items => _items;
  int get unreadCount => _unreadCount;
  LoadState get state => _state;
  String? get errorMessage => _errorMessage;
  bool get hasMore => _nextBeforeId != null;
  bool get isLoadingMore => _loadingMore;

  /// Rute dari notifikasi yang diketuk dan belum dibuka.
  String? get pendingRoute => _pendingRoute;

  /// Dipanggil ChangeNotifierProxyProvider setiap AuthProvider berubah.
  void updateAuth(AuthProvider auth) {
    if (!_hookedToLogout) {
      // Hapus alamat FCM di server selagi token login masih berlaku.
      auth.addBeforeLogout(_unregisterDevice);
      _hookedToLogout = true;
    }

    final userId = auth.isAuthenticated ? auth.user?.id : null;
    if (userId == _userId) return;
    final wasLoggedIn = _userId != null;
    _userId = userId;
    _reset();

    if (userId == null) {
      // Logout karena sesi berakhir (401): cabut FID di HP ini juga.
      if (wasLoggedIn && !_deviceUnregistered) {
        unawaited(_quietly(_push.unregister));
      }
      scheduleMicrotask(_notify);
      return;
    }
    _deviceUnregistered = false;

    scheduleMicrotask(() async {
      // Aplikasi dibuka dari notifikasi saat tertutup (terminated): tandai
      // dibaca dulu agar badge yang dimuat sesudahnya sudah benar.
      final launch = await _push.takeLaunchMessage();
      if (launch != null) await openMessage(launch);
      if (_state == LoadState.idle) unawaited(load());
      await _registerDevice();
    });
  }

  // ------------------------------------------------------------ FCM

  /// FCM: daftarkan HP ini, lalu FID dikirim ke server lewat onRegistered.
  Future<void> _registerDevice() async {
    final known = _push.installationId;
    if (known != null) await _sendInstallationId(known);
    await _quietly(_push.register);
  }

  /// FCM: simpan FID ke server (POST /api/fcm-tokens), sekali per user.
  Future<void> _sendInstallationId(String installationId) async {
    if (_userId == null || installationId == _sentInstallationId) return;
    try {
      await _repository.registerDevice(
        installationId,
        deviceName: _push.deviceName,
      );
      _sentInstallationId = installationId;
    } on ApiException {
      // Offline: dicoba lagi saat aplikasi dibuka berikutnya.
    }
  }

  /// FCM: logout → hapus FID di server, lalu cabut pendaftaran di HP.
  Future<void> _unregisterDevice() async {
    final installationId = _sentInstallationId ?? _push.installationId;
    if (installationId != null) {
      try {
        await _repository.unregisterDevice(installationId);
      } on ApiException {
        // Sudah terhapus / offline: server membuang FID mati saat mengirim.
      }
    }
    _sentInstallationId = null;
    _deviceUnregistered = true;
    await _quietly(_push.unregister);
  }

  /// Deep link: notifikasi di HP diketuk → tandai dibaca & simpan rutenya
  /// untuk dibuka HomeShell.
  Future<void> openMessage(PushMessage message) async {
    if (_userId == null) return;
    final route = message.route;
    if (route != null) openRoute(route);
    final id = message.notificationId;
    if (id != null) await _markReadById(id);
  }

  /// Simpan rute yang harus dibuka HomeShell (deep link).
  void openRoute(String route) {
    if (_userId == null) return;
    _pendingRoute = route;
    _notify();
  }

  /// Ambil (dan hapus) rute yang tertunda.
  String? takePendingRoute() {
    final route = _pendingRoute;
    _pendingRoute = null;
    return route;
  }

  // ------------------------------------------------------------ Kotak Notifikasi

  /// CRUD Read: halaman pertama Kotak Notifikasi + jumlah belum dibaca.
  Future<void> load() async {
    if (_userId == null) return;
    _state = LoadState.loading;
    _errorMessage = null;
    _notify();
    try {
      _applyFirstPage(await _repository.fetchNotifications());
      _state = LoadState.ready;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      _state = LoadState.error;
    }
    _notify();
  }

  /// Muat ulang diam-diam (pesan baru masuk, aplikasi kembali dibuka).
  Future<void> refresh() async {
    if (_userId == null || _state.isLoading) return;
    try {
      _applyFirstPage(await _repository.fetchNotifications());
      _state = LoadState.ready;
      _notify();
    } on ApiException {
      // Biarkan data lama; badge diperbarui di kesempatan berikutnya.
    }
  }

  /// CRUD Read: halaman berikutnya (gulir ke bawah).
  Future<void> loadMore() async {
    final beforeId = _nextBeforeId;
    if (beforeId == null || _loadingMore) return;
    _loadingMore = true;
    _notify();
    try {
      final page = await _repository.fetchNotifications(beforeId: beforeId);
      _items = [..._items, ...page.items];
      _nextBeforeId = page.nextBeforeId;
      _unreadCount = page.unreadCount;
    } on ApiException catch (e) {
      _errorMessage = e.message;
    }
    _loadingMore = false;
    _notify();
  }

  /// CRUD Update: notifikasi dari panel HP (mungkin belum ada di daftar).
  Future<void> _markReadById(int id) async {
    for (final item in _items) {
      if (item.id == id) return markRead(item);
    }
    try {
      await _repository.markRead(id);
      await refresh();
    } on ApiException {
      // Sudah dihapus / offline: tidak mengganggu pembukaan rute.
    }
  }

  /// CRUD Update: tandai dibaca (langsung di layar, lalu ke server).
  Future<void> markRead(AppNotification notification) async {
    if (notification.isRead) return;
    _replace(notification.markedRead(DateTime.now()));
    _unreadCount = (_unreadCount - 1).clamp(0, 1 << 30);
    _notify();
    try {
      await _repository.markRead(notification.id);
    } on ApiException {
      // Gagal: dicocokkan lagi dengan server saat dimuat ulang.
      unawaited(refresh());
    }
  }

  /// CRUD Update: tombol "Tandai semua dibaca".
  Future<bool> markAllRead() async {
    if (_unreadCount == 0) return true;
    final (items, unread) = (_items, _unreadCount);
    final now = DateTime.now();
    _items = [for (final item in _items) item.markedRead(now)];
    _unreadCount = 0;
    _notify();
    try {
      await _repository.markAllRead();
      return true;
    } on ApiException catch (e) {
      _items = items;
      _unreadCount = unread;
      _errorMessage = e.message;
      _notify();
      return false;
    }
  }

  /// Geser untuk hapus: item langsung hilang dari layar, tetapi baru dihapus
  /// di server lewat [delete] setelah SnackBar "Urungkan" lewat.
  void hide(AppNotification notification) {
    final index = _items.indexWhere((item) => item.id == notification.id);
    if (index < 0) return;
    _hidden[notification.id] = (notification, index);
    _items = [..._items]..removeAt(index);
    if (!notification.isRead) {
      _unreadCount = (_unreadCount - 1).clamp(0, 1 << 30);
    }
    _notify();
  }

  /// Tombol "Urungkan": kembalikan item yang digeser.
  void undoHide(AppNotification notification) {
    final hidden = _hidden.remove(notification.id);
    if (hidden == null) return;
    _restore(hidden.$1, hidden.$2);
    _notify();
  }

  /// CRUD Delete: hapus satu notifikasi di server (DELETE /api/notifications/{id}).
  Future<bool> delete(AppNotification notification) async {
    if (!_hidden.containsKey(notification.id)) hide(notification);
    final hidden = _hidden.remove(notification.id);
    if (hidden == null) return true;
    try {
      await _repository.delete(notification.id);
      return true;
    } on ApiException catch (e) {
      _restore(hidden.$1, hidden.$2);
      _errorMessage = e.message;
      _notify();
      return false;
    }
  }

  void clearError() {
    if (_errorMessage == null) return;
    _errorMessage = null;
    _notify();
  }

  // ------------------------------------------------------------ Internal

  void _applyFirstPage(NotificationPage page) {
    // Item yang sedang menunggu "Urungkan" tetap disembunyikan.
    _items = [
      for (final item in page.items)
        if (!_hidden.containsKey(item.id)) item,
    ];
    final hiddenUnread = _hidden.values.where((h) => !h.$1.isRead).length;
    _unreadCount = (page.unreadCount - hiddenUnread).clamp(0, 1 << 30);
    _nextBeforeId = page.nextBeforeId;
  }

  void _restore(AppNotification notification, int index) {
    if (_items.any((item) => item.id == notification.id)) return;
    _items = [..._items]..insert(index.clamp(0, _items.length), notification);
    if (!notification.isRead) _unreadCount++;
  }

  void _replace(AppNotification updated) {
    _items = [
      for (final item in _items) item.id == updated.id ? updated : item,
    ];
  }

  void _reset() {
    _items = const [];
    _unreadCount = 0;
    _state = LoadState.idle;
    _errorMessage = null;
    _nextBeforeId = null;
    _loadingMore = false;
    _sentInstallationId = null;
    _pendingRoute = null;
    _hidden.clear();
  }

  Future<void> _quietly(Future<void> Function() action) async {
    try {
      await action();
    } on Object catch (e) {
      // Mis. emulator tanpa Google Play: aplikasi tetap jalan tanpa push.
      debugPrint('FCM: $e');
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    super.dispose();
  }
}
