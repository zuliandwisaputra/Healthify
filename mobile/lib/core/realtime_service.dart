import 'dart:async';
import 'dart:math' as math;

import 'package:dart_pusher_channels/dart_pusher_channels.dart';
import 'package:flutter/foundation.dart';

/// Pengaturan WebSocket dari `GET /api/realtime/config` (kunci publik Reverb).
/// Host-nya sama dengan alamat API, jadi tidak perlu --dart-define tambahan.
class RealtimeConfig {
  const RealtimeConfig({
    required this.enabled,
    required this.key,
    required this.port,
    required this.scheme,
  });

  factory RealtimeConfig.fromJson(Map<String, dynamic> json) => RealtimeConfig(
    enabled: json['enabled'] as bool? ?? false,
    key: json['key'] as String? ?? '',
    port: json['port'] as int? ?? 8080,
    scheme: json['scheme'] as String? ?? 'http',
  );

  /// false jika server belum memakai Reverb (BROADCAST_CONNECTION bukan reverb).
  final bool enabled;
  final String key;
  final int port;

  /// http → ws://, https → wss://.
  final String scheme;
}

/// Satu event dari channel privat, mis. `ActivityCreated` di `circle.7`.
class RealtimeEvent {
  const RealtimeEvent({
    required this.channel,
    required this.name,
    required this.data,
  });

  /// Nama channel tanpa awalan `private-`, mis. `circle.7`.
  final String channel;

  /// Nama event dari `broadcastAs()` di Laravel.
  final String name;
  final Map<String, dynamic> data;
}

/// Status koneksi WebSocket (ditampilkan sebagai penanda "Live" di layar).
enum RealtimeStatus { offline, connecting, connected }

typedef RealtimeHandler = void Function(RealtimeEvent event);

/// Pegangan satu langganan channel; [cancel] saat layar ditutup.
class RealtimeListener {
  RealtimeListener(this._onCancel);

  final void Function() _onCancel;
  bool _cancelled = false;

  void cancel() {
    if (_cancelled) return;
    _cancelled = true;
    _onCancel();
  }
}

/// WebSocket (Laravel Reverb) dari sisi aplikasi (PRD bagian 8).
/// Dibuat sebagai interface agar tes memakai versi palsu tanpa server.
abstract interface class RealtimeService {
  RealtimeStatus get status;
  Stream<RealtimeStatus> get statusChanges;

  /// Koneksi pulih setelah putus → provider mengambil ulang data lewat REST
  /// agar event yang terlewat selama offline tidak hilang.
  Stream<void> get onReconnected;

  /// Buka satu koneksi untuk user yang login (dipanggil saat login).
  Future<void> connect(String authToken);

  /// Tutup koneksi (logout).
  Future<void> disconnect();

  /// Aplikasi kembali dibuka: sambung lagi sekarang jika sedang terputus.
  void resume();

  /// Dengarkan channel privat, mis. `circle.7`. Beberapa layar boleh
  /// mendengarkan channel yang sama; channel baru ditinggalkan (unsubscribe)
  /// setelah semua pendengarnya [RealtimeListener.cancel].
  RealtimeListener listen(String channel, RealtimeHandler handler);
}

/// WebSocket: implementasi dengan dart_pusher_channels (protokol Pusher yang
/// dipakai Reverb). Izin channel privat diminta ke
/// `POST /api/broadcasting/auth` memakai token Sanctum yang sama dengan REST.
class PusherRealtimeService implements RealtimeService {
  PusherRealtimeService({required String apiBaseUrl, required this._loadConfig})
    : _apiUri = Uri.parse(apiBaseUrl);

  static const _minRetryDelay = Duration(seconds: 1);
  static const _maxRetryDelay = Duration(seconds: 30);

  final Uri _apiUri;
  final Future<RealtimeConfig> Function() _loadConfig;

  final _statusController = StreamController<RealtimeStatus>.broadcast();
  final _reconnectedController = StreamController<void>.broadcast();
  RealtimeStatus _status = RealtimeStatus.offline;

  PusherChannelsClient? _client;
  String? _token;
  int _session = 0;
  bool _everConnected = false;
  Duration _retryDelay = _minRetryDelay;
  Timer? _retryTimer;
  void Function()? _retryNow;
  final List<StreamSubscription<void>> _clientSubscriptions = [];

  /// Pendengar per channel (satu channel bisa didengar beberapa layar).
  final Map<String, List<_Handler>> _handlers = {};
  final Map<String, PrivateChannel> _channels = {};
  final Map<String, StreamSubscription<ChannelReadEvent>> _bindings = {};

  @override
  RealtimeStatus get status => _status;

  @override
  Stream<RealtimeStatus> get statusChanges => _statusController.stream;

  @override
  Stream<void> get onReconnected => _reconnectedController.stream;

  Uri get _authEndpoint {
    final base = _apiUri.toString().replaceFirst(RegExp(r'/+$'), '');
    return Uri.parse('$base/broadcasting/auth');
  }

  @override
  Future<void> connect(String authToken) async {
    if (authToken == _token &&
        (_client != null || _status == RealtimeStatus.connecting)) {
      return;
    }
    await disconnect();
    _token = authToken;
    final session = ++_session;
    _setStatus(RealtimeStatus.connecting);

    final RealtimeConfig config;
    try {
      config = await _loadConfig();
    } on Object catch (e) {
      // Server tidak terjangkau: aplikasi tetap jalan, layar memakai REST.
      debugPrint('Realtime: konfigurasi gagal dimuat: $e');
      if (session == _session) _setStatus(RealtimeStatus.offline);
      return;
    }
    if (session != _session) return;
    if (!config.enabled || config.key.isEmpty) {
      debugPrint('Realtime: Reverb belum aktif di server.');
      _setStatus(RealtimeStatus.offline);
      return;
    }

    final client = PusherChannelsClient.websocket(
      options: PusherChannelsOptions.fromHost(
        scheme: config.scheme == 'https' ? 'wss' : 'ws',
        host: _apiUri.host,
        port: config.port,
        key: config.key,
      ),
      // Gagal tersambung (Reverb mati / Wi-Fi putus): coba lagi dengan jeda
      // yang makin panjang (1 dtk → 30 dtk) agar baterai tidak terkuras.
      connectionErrorHandler: (error, trace, refresh) {
        debugPrint('Realtime: koneksi gagal: $error');
        _setStatus(RealtimeStatus.offline);
        _scheduleRetry(refresh);
      },
    );
    _client = client;
    _clientSubscriptions
      ..add(client.lifecycleStream.listen(_onLifecycle))
      ..add(client.onConnectionEstablished.listen((_) => _onEstablished()));

    for (final channel in _handlers.keys) {
      _openChannel(channel);
    }
    unawaited(_connectQuietly(client));
  }

  @override
  Future<void> disconnect() async {
    _session++;
    _retryTimer?.cancel();
    _retryTimer = null;
    _retryNow = null;
    for (final binding in _bindings.values) {
      unawaited(binding.cancel());
    }
    _bindings.clear();
    _channels.clear();
    for (final subscription in _clientSubscriptions) {
      unawaited(subscription.cancel());
    }
    _clientSubscriptions.clear();
    final client = _client;
    _client = null;
    _token = null;
    _everConnected = false;
    _retryDelay = _minRetryDelay;
    if (client != null && !client.isDisposed) client.dispose();
    _setStatus(RealtimeStatus.offline);
  }

  @override
  void resume() {
    final token = _token;
    if (_client == null) {
      // Konfigurasi gagal dimuat sebelumnya (server mati): coba lagi.
      if (token != null && _status == RealtimeStatus.offline) {
        unawaited(connect(token));
      }
      return;
    }
    final retry = _retryNow;
    if (retry == null) return;
    _retryTimer?.cancel();
    _retryTimer = null;
    _retryNow = null;
    _retryDelay = _minRetryDelay;
    retry();
  }

  @override
  RealtimeListener listen(String channel, RealtimeHandler handler) {
    final entry = _Handler(handler);
    final handlers = _handlers.putIfAbsent(channel, () => []);
    handlers.add(entry);
    if (handlers.length == 1) _openChannel(channel);

    return RealtimeListener(() {
      final current = _handlers[channel];
      if (current == null || !current.remove(entry)) return;
      if (current.isEmpty) {
        _handlers.remove(channel);
        _closeChannel(channel);
      }
    });
  }

  // ------------------------------------------------------------ Internal

  Future<void> _connectQuietly(PusherChannelsClient client) async {
    try {
      await client.connect();
    } on Object catch (e) {
      debugPrint('Realtime: $e');
    }
  }

  void _onLifecycle(PusherChannelsClientLifeCycleState state) {
    switch (state) {
      case PusherChannelsClientLifeCycleState.establishedConnection:
        _setStatus(RealtimeStatus.connected);
      case PusherChannelsClientLifeCycleState.pendingConnection:
      case PusherChannelsClientLifeCycleState.reconnecting:
        if (_status != RealtimeStatus.connected) {
          _setStatus(RealtimeStatus.connecting);
        }
      case PusherChannelsClientLifeCycleState.connectionError:
      case PusherChannelsClientLifeCycleState.disconnected:
        _setStatus(RealtimeStatus.offline);
      case PusherChannelsClientLifeCycleState.disposed:
      case PusherChannelsClientLifeCycleState.gotPusherError:
      case PusherChannelsClientLifeCycleState.inactive:
        break;
    }
  }

  /// Tersambung (pertama kali atau setelah putus): langganan semua channel
  /// aktif dikirim ulang, lalu provider diminta mengambil ulang data.
  void _onEstablished() {
    _retryDelay = _minRetryDelay;
    _retryTimer?.cancel();
    _retryTimer = null;
    _retryNow = null;
    _setStatus(RealtimeStatus.connected);
    for (final channel in _channels.values) {
      channel.subscribe();
    }
    if (_everConnected) _reconnectedController.add(null);
    _everConnected = true;
  }

  void _scheduleRetry(void Function() refresh) {
    _retryTimer?.cancel();
    _retryNow = refresh;
    _retryTimer = Timer(_retryDelay, () {
      _retryNow = null;
      refresh();
    });
    _retryDelay = Duration(
      milliseconds: math.min(
        _retryDelay.inMilliseconds * 2,
        _maxRetryDelay.inMilliseconds,
      ),
    );
  }

  void _openChannel(String name) {
    final client = _client;
    final token = _token;
    if (client == null || token == null || _channels.containsKey(name)) return;

    final channel = client.privateChannel(
      'private-$name',
      authorizationDelegate:
          EndpointAuthorizableChannelTokenAuthorizationDelegate.forPrivateChannel(
            authorizationEndpoint: _authEndpoint,
            headers: {
              'Authorization': 'Bearer $token',
              'Accept': 'application/json',
            },
            onAuthFailed: (error, _) =>
                debugPrint('Realtime: izin channel $name ditolak: $error'),
          ),
    );
    _channels[name] = channel;
    _bindings[name] = channel.bindToAll().listen(
      (event) => _dispatch(name, event),
    );
    if (_status == RealtimeStatus.connected) channel.subscribe();
  }

  void _closeChannel(String name) {
    unawaited(_bindings.remove(name)?.cancel());
    final channel = _channels.remove(name);
    final client = _client;
    if (channel == null || client == null || client.isDisposed) return;
    try {
      channel.unsubscribe();
    } on Object catch (e) {
      debugPrint('Realtime: $e');
    }
  }

  void _dispatch(String channel, ChannelReadEvent event) {
    // Event internal protokol (pusher:..., pusher_internal:...) dilewati.
    if (event.name.startsWith('pusher')) return;
    final data = event.tryGetDataAsMap();
    if (data == null) return;
    final realtimeEvent = RealtimeEvent(
      channel: channel,
      name: event.name,
      data: data,
    );
    for (final handler in [...?_handlers[channel]]) {
      handler.callback(realtimeEvent);
    }
  }

  void _setStatus(RealtimeStatus status) {
    if (_status == status) return;
    _status = status;
    _statusController.add(status);
  }
}

/// Pembungkus agar fungsi yang sama bisa didaftarkan dua kali dan dilepas
/// satu per satu.
class _Handler {
  _Handler(this.callback);

  final RealtimeHandler callback;
}

/// Tanpa WebSocket (bawaan tes & sebelum Reverb dipasang): selalu offline,
/// layar tetap memakai REST + tarik-untuk-segarkan.
class OfflineRealtimeService implements RealtimeService {
  const OfflineRealtimeService();

  @override
  RealtimeStatus get status => RealtimeStatus.offline;

  @override
  Stream<RealtimeStatus> get statusChanges => const Stream.empty();

  @override
  Stream<void> get onReconnected => const Stream.empty();

  @override
  Future<void> connect(String authToken) async {}

  @override
  Future<void> disconnect() async {}

  @override
  void resume() {}

  @override
  RealtimeListener listen(String channel, RealtimeHandler handler) =>
      RealtimeListener(() {});
}
