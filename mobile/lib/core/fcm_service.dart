import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Color;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Pesan push dari server: diterima saat aplikasi terbuka, atau diketuk
/// pengguna dari panel notifikasi.
@immutable
class PushMessage {
  const PushMessage({
    this.title,
    this.body,
    this.type,
    this.route,
    this.notificationId,
  });

  factory PushMessage.fromRemote(RemoteMessage message) => PushMessage(
    title: message.notification?.title,
    body: message.notification?.body,
    type: message.data['type'] as String?,
    route: appRoute(message.data['route']),
    notificationId: int.tryParse('${message.data['notification_id'] ?? ''}'),
  );

  /// Kebalikan [toPayload]: data notifikasi lokal yang diketuk.
  factory PushMessage.fromPayload(String? payload) {
    if (payload == null || payload.isEmpty) return const PushMessage();
    try {
      final data = jsonDecode(payload);
      if (data is Map<String, dynamic>) {
        return PushMessage(
          route: appRoute(data['route']),
          notificationId: (data['notification_id'] as num?)?.toInt(),
        );
      }
    } on FormatException {
      // Payload lama berisi rute saja.
    }
    return PushMessage(route: appRoute(payload));
  }

  final String? title;
  final String? body;
  final String? type;

  /// Rute go_router dari data FCM (mis. `/circle/challenge/5`).
  final String? route;

  /// Id baris di Kotak Notifikasi (app_notifications) di server.
  final int? notificationId;

  /// Ada yang bisa dilakukan saat diketuk (buka rute / tandai dibaca).
  bool get isActionable => route != null || notificationId != null;

  /// Data notifikasi lokal (flutter_local_notifications hanya menyimpan teks).
  String toPayload() =>
      jsonEncode({'route': route, 'notification_id': notificationId});
}

/// Hanya rute di dalam aplikasi ("/...") yang boleh dibuka dari notifikasi.
String? appRoute(Object? value) =>
    value is String && value.startsWith('/') && !value.startsWith('//')
    ? value
    : null;

/// Push notification (FCM) dari sisi aplikasi. Dibuat sebagai interface agar
/// tes memakai versi palsu tanpa Firebase.
abstract interface class PushService {
  /// Firebase Installation ID (FID) HP ini; null jika belum terdaftar.
  String? get installationId;

  /// Nama perangkat yang dikirim ke server (ditampilkan di check-fcm).
  String get deviceName;

  /// FID baru / berubah → aplikasi mengirimnya ke server.
  Stream<String> get onRegistered;

  /// Pesan yang masuk saat aplikasi terbuka (foreground).
  Stream<PushMessage> get onForegroundMessage;

  /// Notifikasi yang diketuk saat aplikasi di latar atau terbuka.
  Stream<PushMessage> get onOpened;

  /// Siapkan channel Android & listener. Dipanggil sekali di main().
  Future<void> init();

  /// Daftarkan HP ini ke FCM; hasilnya datang lewat [onRegistered].
  Future<void> register();

  /// Cabut pendaftaran HP ini dari FCM (saat logout).
  Future<void> unregister();

  /// Notifikasi yang membuka aplikasi dari keadaan tertutup (sekali pakai).
  Future<PushMessage?> takeLaunchMessage();
}

/// FCM: menerima push notification dari server Laravel (PRD bagian 8).
///
/// - Foreground: FCM tidak menampilkan apa-apa, jadi notifikasi ditampilkan
///   sendiri lewat flutter_local_notifications.
/// - Background: Android menampilkan notifikasi; saat diketuk →
///   `onMessageOpenedApp` membuka rute dari `data.route`.
/// - Tertutup (terminated): `getInitialMessage` memberi pesan yang membuka
///   aplikasi, rutenya dibuka setelah login terbaca.
/// - Alamat HP memakai Firebase Installation ID (FID) dari `register()` /
///   `onRegistered`, pengganti `getToken()` / `onTokenRefresh` yang deprecated.
class FcmService implements PushService {
  FcmService({
    FirebaseMessaging? messaging,
    FlutterLocalNotificationsPlugin? localNotifications,
  }) : _messagingOverride = messaging,
       _local = localNotifications ?? FlutterLocalNotificationsPlugin();

  /// Channel Android (harus sama dengan NotificationType::androidChannel() di server).
  static const remindersChannel = AndroidNotificationChannel(
    'healthify_reminders',
    'Pengingat obat & air',
    description: 'Pengingat minum obat, obat terlewat, dan minum air.',
    importance: Importance.high,
  );
  static const circleChannel = AndroidNotificationChannel(
    'healthify_circle',
    'Circle & tantangan',
    description: 'Colek, anggota baru, tantangan baru, dan disalip.',
    importance: Importance.high,
  );

  static const _icon = 'ic_stat_healthify';
  static const _color = Color(0xFF1F5C46);

  final FirebaseMessaging? _messagingOverride;
  final FlutterLocalNotificationsPlugin _local;

  /// Pesan foreground yang tidak perlu dijadikan banner, mis. colek yang
  /// sudah tampil sebagai toast realtime (WebSocket tersambung).
  bool Function(PushMessage message)? hideForeground;
  final _registered = StreamController<String>.broadcast();
  final _foreground = StreamController<PushMessage>.broadcast();
  final _opened = StreamController<PushMessage>.broadcast();

  FirebaseMessaging get _messaging =>
      _messagingOverride ?? FirebaseMessaging.instance;

  String? _fid;
  PushMessage? _launchMessage;
  bool _initialized = false;

  @override
  String? get installationId => _fid;

  @override
  String get deviceName =>
      Platform.isAndroid ? 'Android' : Platform.operatingSystem;

  @override
  Stream<String> get onRegistered => _registered.stream;

  @override
  Stream<PushMessage> get onForegroundMessage => _foreground.stream;

  @override
  Stream<PushMessage> get onOpened => _opened.stream;

  @override
  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;

    // 1. flutter_local_notifications: ikon kecil + aksi saat notifikasi
    //    foreground diketuk (payload = rute go_router + id notifikasi).
    await _local.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings(_icon),
      ),
      onDidReceiveNotificationResponse: (response) =>
          _open(PushMessage.fromPayload(response.payload)),
    );
    final android = _local
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await android?.createNotificationChannel(remindersChannel);
    await android?.createNotificationChannel(circleChannel);

    // 2. FID HP ini (dipakai server sebagai alamat kirim FCM).
    _messaging.onRegistered.listen((fid) {
      _fid = fid;
      _registered.add(fid);
    });
    _messaging.onUnregistered.listen((fid) {
      if (_fid == fid) _fid = null;
    });

    // 3. Foreground: tampilkan sendiri + beri tahu provider (badge & kotak).
    FirebaseMessaging.onMessage.listen(_showForeground);

    // 4. Background: notifikasi sistem diketuk → buka rutenya.
    FirebaseMessaging.onMessageOpenedApp.listen(
      (message) => _open(PushMessage.fromRemote(message)),
    );

    // 5. Terminated: aplikasi dibuka dari notifikasi FCM, atau dari
    //    notifikasi lokal yang muncul sebelum aplikasi ditutup.
    final initial = await _messaging.getInitialMessage();
    if (initial != null) {
      _launchMessage = PushMessage.fromRemote(initial);
    } else {
      final launch = await _local.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp ?? false) {
        _launchMessage = PushMessage.fromPayload(
          launch!.notificationResponse?.payload,
        );
      }
    }
  }

  @override
  Future<void> register() => _messaging.register();

  @override
  Future<void> unregister() async {
    await _messaging.unregister();
    _fid = null;
  }

  @override
  Future<PushMessage?> takeLaunchMessage() async {
    final message = _launchMessage;
    _launchMessage = null;
    return message != null && message.isActionable ? message : null;
  }

  Future<void> _showForeground(RemoteMessage message) async {
    final push = PushMessage.fromRemote(message);
    _foreground.add(push);
    if (hideForeground?.call(push) ?? false) return;

    final notification = message.notification;
    if (notification == null) return;
    final channel = notification.android?.channelId == circleChannel.id
        ? circleChannel
        : remindersChannel;

    await _local.show(
      id: push.notificationId ?? (message.messageId.hashCode & 0x7fffffff),
      title: notification.title,
      body: notification.body,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          channel.id,
          channel.name,
          channelDescription: channel.description,
          importance: Importance.high,
          priority: Priority.high,
          icon: _icon,
          color: _color,
        ),
      ),
      payload: push.toPayload(),
    );
  }

  void _open(PushMessage message) {
    if (message.isActionable) _opened.add(message);
  }
}
