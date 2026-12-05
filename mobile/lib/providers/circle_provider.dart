import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/api_client.dart';
import '../core/load_state.dart';
import '../core/realtime_service.dart';
import '../models/challenge.dart';
import '../models/circle.dart';
import '../models/medication.dart';
import '../repositories/challenge_repo.dart';
import '../repositories/circle_repo.dart';
import 'auth_provider.dart';

/// Provider (ChangeNotifier) #5 — Health Circle: daftar circle, anggota &
/// data yang dibagikan, feed aktivitas, colek, pendamping, privasi berbagi,
/// serta tantangan & leaderboard.
///
/// Data dimuat lewat REST saat layar dibuka, lalu diperbarui realtime lewat
/// WebSocket (Laravel Reverb, Fase 5):
/// - `circle.{id}` (semua circle saya, sejak daftar dimuat): feed bertambah,
///   anggota baru, dan colek untuk saya (toast di layar mana pun).
/// - `challenge.{id}` (selama Leaderboard dibuka): urutan peserta.
/// - `caregiver.{id}` (selama Pantau Pendamping dibuka): status dosis.
/// Setelah koneksi pulih, data diambil ulang agar event yang terlewat tidak hilang.
class CircleProvider extends ChangeNotifier {
  CircleProvider({
    required CircleRepository circleRepository,
    required ChallengeRepository challengeRepository,
    this._realtime = const OfflineRealtimeService(),
  }) : _circleRepo = circleRepository,
       _challengeRepo = challengeRepository {
    _realtimeSubscriptions = [
      // Penanda "Live" di layar ikut berubah saat koneksi putus/tersambung.
      _realtime.statusChanges.listen((_) => _notify()),
      _realtime.onReconnected.listen((_) => _refetchAfterReconnect()),
    ];
  }

  final CircleRepository _circleRepo;
  final ChallengeRepository _challengeRepo;
  final RealtimeService _realtime;
  late final List<StreamSubscription<Object?>> _realtimeSubscriptions;

  /// WebSocket: langganan per circle, per tantangan, dan per pasien.
  final Map<int, RealtimeListener> _circleListeners = {};
  final Map<int, List<RealtimeListener>> _challengeWatchers = {};
  final Map<int, List<RealtimeListener>> _patientWatchers = {};
  final _nudgeAlerts = StreamController<NudgeAlert>.broadcast();

  /// Item yang baru datang lewat WebSocket (untuk animasi/sorotan di layar).
  final Set<int> _liveActivityIds = {};
  final Map<int, Set<int>> _leaderboardChanges = {};
  final Map<int, int> _leaderboardRevisions = {};
  final Set<int> _liveDoseIds = {};

  List<CircleSummary> _circles = const [];
  LoadState _state = LoadState.idle;
  String? _errorMessage;
  bool _busy = false;
  int? _userId;
  int? _selectedId;
  Set<SharedMetric>? _sharedMetrics;
  bool _disposed = false;

  final Map<int, Loadable<CircleDetail>> _details = {};
  final Map<int, List<CircleActivity>> _feeds = {};
  final Map<int, int?> _feedCursors = {};
  final Set<int> _feedLoadingMore = {};
  final Map<int, List<Challenge>> _challenges = {};
  final Map<int, Loadable<Leaderboard>> _leaderboards = {};
  final Map<int, Loadable<PatientToday>> _patients = {};

  List<CircleSummary> get circles => _circles;
  LoadState get state => _state;
  String? get errorMessage => _errorMessage;
  bool get isBusy => _busy;

  /// Id user yang login (untuk keluar dari circle & mencari pendamping).
  int? get userId => _userId;

  /// Circle yang sedang ditampilkan di tab Circle.
  CircleSummary? get selectedCircle {
    for (final c in _circles) {
      if (c.id == _selectedId) return c;
    }
    return _circles.isEmpty ? null : _circles.first;
  }

  Loadable<CircleDetail> detail(int circleId) =>
      _details[circleId] ?? const Loadable();

  List<CircleActivity> feed(int circleId) => _feeds[circleId] ?? const [];
  bool hasMoreFeed(int circleId) => _feedCursors[circleId] != null;
  bool isLoadingMoreFeed(int circleId) => _feedLoadingMore.contains(circleId);

  List<Challenge> challengesOf(int circleId) =>
      _challenges[circleId] ?? const [];

  /// Tantangan untuk kartu di tab Circle: yang berjalan & saya ikuti dulu,
  /// lalu yang berjalan, lalu yang akan datang.
  Challenge? featuredChallenge(int circleId) {
    final list = challengesOf(circleId);
    bool active(Challenge c) => c.status == ChallengeStatus.active;
    return list.where((c) => active(c) && c.joined).firstOrNull ??
        list.where(active).firstOrNull ??
        list.where((c) => c.status == ChallengeStatus.upcoming).firstOrNull;
  }

  Loadable<Leaderboard> leaderboard(int challengeId) =>
      _leaderboards[challengeId] ?? const Loadable();

  /// Tantangan dari data yang sudah dimuat (leaderboard atau daftar circle).
  Challenge? challengeById(int id) {
    final fromBoard = _leaderboards[id]?.value?.challenge;
    if (fromBoard != null) return fromBoard;
    for (final list in _challenges.values) {
      for (final c in list) {
        if (c.id == id) return c;
      }
    }
    return null;
  }

  Loadable<PatientToday> patient(int patientId) =>
      _patients[patientId] ?? const Loadable();

  /// WebSocket tersambung → layar menampilkan penanda "Live".
  bool get isLive => _realtime.status == RealtimeStatus.connected;

  /// Colek untuk saya yang masuk lewat WebSocket (HomeShell menampilkan toast).
  Stream<NudgeAlert> get nudgeAlerts => _nudgeAlerts.stream;

  /// Aktivitas feed ini baru datang lewat WebSocket (bukan dari muat awal).
  bool arrivedLive(int activityId) => _liveActivityIds.contains(activityId);

  /// Peserta yang progres/peringkatnya baru berubah lewat WebSocket.
  Set<int> leaderboardChanges(int challengeId) =>
      _leaderboardChanges[challengeId] ?? const {};

  /// Bertambah setiap leaderboard diperbarui lewat WebSocket (memicu sorotan).
  int leaderboardRevision(int challengeId) =>
      _leaderboardRevisions[challengeId] ?? 0;

  /// Dosis yang statusnya baru berubah lewat WebSocket (layar S12).
  bool doseChangedLive(int doseId) => _liveDoseIds.contains(doseId);

  /// Metrik yang saya bagikan ke circle (default: skor & langkah).
  Set<SharedMetric> get sharedMetrics =>
      _sharedMetrics ?? SharedMetric.defaults;

  /// Dipanggil ChangeNotifierProxyProvider saat user login/logout.
  void updateAuth(AuthProvider auth) {
    final userId = auth.isAuthenticated ? auth.user?.id : null;
    if (userId == _userId) return;
    _userId = userId;
    _reset();
    if (userId == null) {
      scheduleMicrotask(_notify);
    } else {
      scheduleMicrotask(load);
    }
  }

  // ------------------------------------------------------------ Circle

  /// CRUD Read: daftar circle, lalu detail circle yang dipilih.
  Future<void> load() async {
    _state = LoadState.loading;
    _errorMessage = null;
    _notify();
    try {
      _circles = await _circleRepo.fetchCircles();
      _state = LoadState.ready;
      _syncCircleChannels();
    } on ApiException catch (e) {
      _errorMessage = e.message;
      _state = LoadState.error;
      _notify();
      return;
    }
    _notify();
    final selected = selectedCircle;
    if (selected != null) await loadCircle(selected.id);
  }

  /// Ganti circle yang tampil di tab Circle.
  void selectCircle(int circleId) {
    if (_selectedId == circleId) return;
    _selectedId = circleId;
    _notify();
    if (detail(circleId).state == LoadState.idle) loadCircle(circleId);
  }

  /// Deep link notifikasi colek: tampilkan circle ini & muat ulang feed-nya.
  void focusCircle(int circleId) {
    _selectedId = circleId;
    _notify();
    // Daftar belum dimuat → load() nanti memuat circle yang dipilih ini.
    if (_state == LoadState.ready) loadCircle(circleId);
  }

  /// CRUD Read: anggota (+data yang dibagikan), feed halaman pertama, dan
  /// tantangan satu circle sekaligus.
  Future<void> loadCircle(int circleId) async {
    _details[circleId] = detail(circleId).loading();
    _notify();
    try {
      final results = await Future.wait([
        _circleRepo.fetchCircle(circleId),
        _circleRepo.fetchActivities(circleId),
        _challengeRepo.fetchChallenges(circleId),
      ]);
      _setDetail(results[0] as CircleDetail);
      final page = results[1] as FeedPage;
      _feeds[circleId] = page.items;
      _feedCursors[circleId] = page.nextBeforeId;
      _challenges[circleId] = results[2] as List<Challenge>;
    } on ApiException catch (e) {
      if (e.statusCode == 404) {
        // Circle dihapus atau saya sudah dikeluarkan.
        _forget(circleId);
        _details[circleId] = const Loadable<CircleDetail>().failed(
          'Circle ini tidak ditemukan atau kamu sudah bukan anggotanya.',
        );
      } else {
        _details[circleId] = detail(circleId).failed(e.message);
      }
    }
    _notify();
  }

  /// CRUD Read: aktivitas yang lebih lama (gulir ke bawah).
  Future<void> loadMoreFeed(int circleId) async {
    final cursor = _feedCursors[circleId];
    if (cursor == null || _feedLoadingMore.contains(circleId)) return;
    _feedLoadingMore.add(circleId);
    _notify();
    try {
      final page = await _circleRepo.fetchActivities(
        circleId,
        beforeId: cursor,
      );
      _feeds[circleId] = [...feed(circleId), ...page.items];
      _feedCursors[circleId] = page.nextBeforeId;
    } on ApiException catch (e) {
      _errorMessage = e.message;
    } finally {
      _feedLoadingMore.remove(circleId);
      _notify();
    }
  }

  /// CRUD Create: buat circle baru. Mengembalikan id circle (null = gagal).
  Future<int?> createCircle({required String name, required String icon}) =>
      _run(() async {
        final created = await _circleRepo.createCircle(name: name, icon: icon);
        _adopt(created);
        return created.id;
      });

  /// CRUD Create: gabung circle dengan kode undangan.
  Future<int?> joinCircle(String inviteCode) => _run(() async {
    final joined = await _circleRepo.joinCircle(inviteCode);
    _adopt(joined);
    return joined.id;
  });

  /// CRUD Update: ubah nama/ikon circle (khusus pemilik).
  Future<bool> updateCircle(
    int circleId, {
    required String name,
    required String icon,
  }) => _ok(() async {
    _setDetail(
      await _circleRepo.updateCircle(circleId, name: name, icon: icon),
    );
  });

  /// CRUD Update: buat kode undangan baru (kode lama tidak berlaku).
  Future<bool> regenerateInviteCode(int circleId) => _ok(() async {
    _setDetail(await _circleRepo.updateCircle(circleId, regenerateCode: true));
  });

  /// CRUD Delete: hapus circle (khusus pemilik).
  Future<bool> deleteCircle(int circleId) => _ok(() async {
    await _circleRepo.deleteCircle(circleId);
    _forget(circleId);
  });

  /// CRUD Delete: keluar dari circle.
  Future<bool> leaveCircle(int circleId) => _ok(() async {
    final me = detail(circleId).value?.me?.userId ?? _userId;
    if (me == null) return;
    await _circleRepo.removeMember(circleId, me);
    _forget(circleId);
  });

  /// CRUD Delete: pemilik mengeluarkan anggota.
  Future<bool> removeMember(int circleId, int memberId) => _ok(() async {
    await _circleRepo.removeMember(circleId, memberId);
    _setDetail(await _circleRepo.fetchCircle(circleId));
  });

  // ------------------------------------------------------ Pendamping

  /// CRUD Create: [caregiverId] menjadi pendamping obat [patientId].
  Future<bool> assignCaregiver(
    int circleId, {
    required int caregiverId,
    required int patientId,
  }) => _ok(() async {
    _setDetail(
      await _circleRepo.assignCaregiver(
        circleId,
        caregiverId: caregiverId,
        patientId: patientId,
      ),
    );
  });

  /// CRUD Delete: cabut pendamping.
  Future<bool> removeCaregiver(int circleId, CaregiverLink link) =>
      _ok(() async {
        await _circleRepo.removeCaregiver(link.id);
        final current = detail(circleId).value;
        if (current != null) {
          _setDetail(
            current.copyWith(
              caregivers: [
                for (final c in current.caregivers)
                  if (c.id != link.id) c,
              ],
            ),
          );
        }
      });

  /// WebSocket: layar Pantau Pendamping (S12) dibuka → dengarkan
  /// `caregiver.{patientId}`. Panggil [unwatchPatient] saat layar ditutup.
  void watchPatient(int patientId) {
    _patientWatchers
        .putIfAbsent(patientId, () => [])
        .add(_realtime.listen('caregiver.$patientId', _onPatientEvent));
  }

  void unwatchPatient(int patientId) {
    final listeners = _patientWatchers[patientId];
    if (listeners == null || listeners.isEmpty) return;
    listeners.removeLast().cancel();
    if (listeners.isEmpty) _patientWatchers.remove(patientId);
  }

  /// CRUD Read: status obat hari ini orang yang saya dampingi (S12).
  Future<void> loadPatient(int patientId) async {
    _patients[patientId] = patient(patientId).loading();
    _notify();
    try {
      final data = await _circleRepo.fetchPatientToday(patientId);
      _patients[patientId] = Loadable(value: data, state: LoadState.ready);
    } on ApiException catch (e) {
      _patients[patientId] = patient(patientId).failed(e.message);
    }
    _notify();
  }

  // ----------------------------------------------------- Colek & privasi

  /// CRUD Create: colek anggota (maks. 3x per hari per orang).
  Future<bool> nudge(int circleId, CircleMember member, {String? message}) =>
      _ok(() async {
        try {
          final left = await _circleRepo.nudge(
            circleId,
            member.userId,
            message: message,
          );
          _setNudgesLeft(circleId, member.userId, left);
        } on ApiException catch (e) {
          if (e.statusCode == 429) _setNudgesLeft(circleId, member.userId, 0);
          rethrow;
        }
        unawaited(_reloadFeed(circleId));
      });

  /// CRUD Read: metrik yang saya bagikan.
  Future<void> loadSharedMetrics() async {
    try {
      _sharedMetrics = await _circleRepo.fetchSharedMetrics();
    } on ApiException catch (e) {
      _errorMessage = e.message;
    }
    _notify();
  }

  /// CRUD Update: nyalakan/matikan satu metrik. Tampilan langsung berubah
  /// (optimistis), lalu dikembalikan jika server gagal.
  Future<bool> setMetricShared(SharedMetric metric, bool shared) async {
    final previous = sharedMetrics;
    final next = {...previous};
    shared ? next.add(metric) : next.remove(metric);
    _sharedMetrics = next;
    _errorMessage = null;
    _notify();
    try {
      _sharedMetrics = await _circleRepo.saveSharedMetrics(next);
      _notify();
      // Baris "saya" di circle yang tampil ikut berubah.
      final selected = selectedCircle;
      if (selected != null) unawaited(_reloadDetail(selected.id));
      return true;
    } on ApiException catch (e) {
      _sharedMetrics = previous;
      _errorMessage = e.message;
      _notify();
      return false;
    }
  }

  // ----------------------------------------------------------- Tantangan

  /// WebSocket: layar Leaderboard (S9) dibuka → dengarkan `challenge.{id}`.
  /// Panggil [unwatchChallenge] saat layar ditutup.
  void watchChallenge(int challengeId) {
    _challengeWatchers
        .putIfAbsent(challengeId, () => [])
        .add(_realtime.listen('challenge.$challengeId', _onChallengeEvent));
  }

  void unwatchChallenge(int challengeId) {
    final listeners = _challengeWatchers[challengeId];
    if (listeners == null || listeners.isEmpty) return;
    listeners.removeLast().cancel();
    if (listeners.isEmpty) _challengeWatchers.remove(challengeId);
  }

  /// CRUD Read: tantangan beserta peringkat peserta.
  Future<void> loadLeaderboard(int challengeId) async {
    _leaderboards[challengeId] = leaderboard(challengeId).loading();
    _notify();
    try {
      final board = await _challengeRepo.fetchLeaderboard(challengeId);
      _leaderboards[challengeId] = Loadable(
        value: board,
        state: LoadState.ready,
      );
      _upsertChallenge(board.challenge);
    } on ApiException catch (e) {
      _leaderboards[challengeId] = leaderboard(challengeId).failed(e.message);
    }
    _notify();
  }

  /// CRUD Create: buat tantangan (pembuat otomatis ikut).
  Future<Challenge?> createChallenge(ChallengeInput input) => _run(() async {
    final created = await _challengeRepo.createChallenge(input);
    _upsertChallenge(created);
    unawaited(_reloadFeed(created.circleId));
    return created;
  });

  /// CRUD Update: ubah tantangan yang belum dimulai.
  Future<bool> updateChallenge(int challengeId, ChallengeInput input) =>
      _ok(() async {
        _upsertChallenge(
          await _challengeRepo.updateChallenge(challengeId, input),
        );
        await _reloadLeaderboard(challengeId);
      });

  /// CRUD Delete: hapus tantangan.
  Future<bool> deleteChallenge(Challenge challenge) => _ok(() async {
    await _challengeRepo.deleteChallenge(challenge.id);
    _challenges[challenge.circleId] = [
      for (final c in challengesOf(challenge.circleId))
        if (c.id != challenge.id) c,
    ];
    _leaderboards.remove(challenge.id);
  });

  /// CRUD Create: ikut tantangan.
  Future<bool> joinChallenge(Challenge challenge) => _ok(() async {
    _upsertChallenge(await _challengeRepo.joinChallenge(challenge.id));
    await _reloadLeaderboard(challenge.id);
    unawaited(_reloadFeed(challenge.circleId));
  });

  /// CRUD Delete: keluar dari tantangan.
  Future<bool> leaveChallenge(Challenge challenge) => _ok(() async {
    _upsertChallenge(await _challengeRepo.leaveChallenge(challenge.id));
    await _reloadLeaderboard(challenge.id);
  });

  void clearError() {
    _errorMessage = null;
    _notify();
  }

  // ------------------------------------------------------------- Internal

  /// Jalankan aksi tulis; null jika gagal (pesan di [errorMessage]).
  Future<T?> _run<T extends Object>(Future<T> Function() action) async {
    if (_busy) return null;
    _busy = true;
    _errorMessage = null;
    _notify();
    try {
      return await action();
    } on ApiException catch (e) {
      _errorMessage = e.message;
      return null;
    } finally {
      _busy = false;
      _notify();
    }
  }

  Future<bool> _ok(Future<void> Function() action) async =>
      await _run(() async {
        await action();
        return true;
      }) ??
      false;

  /// Circle baru (dibuat/diikuti) langsung dipilih & dimuat lengkap.
  void _adopt(CircleDetail circle) {
    _setDetail(circle);
    _selectedId = circle.id;
    _feeds.remove(circle.id);
    unawaited(loadCircle(circle.id));
  }

  /// Simpan detail & samakan ringkasannya di daftar circle.
  void _setDetail(CircleDetail circle) {
    _details[circle.id] = Loadable(value: circle, state: LoadState.ready);
    final summary = CircleSummary.fromDetail(circle);
    final index = _circles.indexWhere((c) => c.id == circle.id);
    _circles = index < 0
        ? [..._circles, summary]
        : [
            for (final c in _circles)
              if (c.id == circle.id) summary else c,
          ];
    if (index < 0) _syncCircleChannels();
  }

  void _forget(int circleId) {
    _circles = [
      for (final c in _circles)
        if (c.id != circleId) c,
    ];
    _details.remove(circleId);
    _feeds.remove(circleId);
    _feedCursors.remove(circleId);
    for (final c in _challenges.remove(circleId) ?? const <Challenge>[]) {
      _leaderboards.remove(c.id);
    }
    if (_selectedId == circleId) _selectedId = null;
    _syncCircleChannels();
  }

  void _setNudgesLeft(int circleId, int memberId, int left) {
    final current = detail(circleId).value;
    if (current == null) return;
    _setDetail(
      current.copyWith(
        members: [
          for (final m in current.members)
            if (m.userId == memberId) m.copyWith(nudgesLeft: left) else m,
        ],
      ),
    );
  }

  /// Tambah/ganti tantangan di daftar circle-nya (urut: berjalan, akan
  /// datang, selesai — sama seperti server).
  void _upsertChallenge(Challenge challenge) {
    final list = [...challengesOf(challenge.circleId)];
    final index = list.indexWhere((c) => c.id == challenge.id);
    index < 0 ? list.insert(0, challenge) : list[index] = challenge;
    const order = [
      ChallengeStatus.active,
      ChallengeStatus.upcoming,
      ChallengeStatus.finished,
    ];
    mergeSort(
      list,
      compare: (a, b) =>
          order.indexOf(a.status).compareTo(order.indexOf(b.status)),
    );
    _challenges[challenge.circleId] = list;

    final board = _leaderboards[challenge.id];
    if (board?.value != null) {
      _leaderboards[challenge.id] = Loadable(
        value: Leaderboard(
          challenge: challenge,
          entries: board!.value!.entries,
        ),
        state: board.state,
        error: board.error,
      );
    }
  }

  // Pemuatan ulang di latar: gagal pun tidak mengganggu aksi utama.
  Future<void> _reloadFeed(int circleId) async {
    try {
      final page = await _circleRepo.fetchActivities(circleId);
      _feeds[circleId] = page.items;
      _feedCursors[circleId] = page.nextBeforeId;
      _notify();
    } on ApiException {
      // Diabaikan; feed dimuat lagi saat tarik-untuk-segarkan.
    }
  }

  Future<void> _reloadDetail(int circleId) async {
    try {
      _setDetail(await _circleRepo.fetchCircle(circleId));
      _notify();
    } on ApiException {
      // Diabaikan.
    }
  }

  Future<void> _reloadLeaderboard(int challengeId) async {
    try {
      final board = await _challengeRepo.fetchLeaderboard(challengeId);
      _leaderboards[challengeId] = Loadable(
        value: board,
        state: LoadState.ready,
      );
    } on ApiException {
      // Diabaikan.
    }
  }

  Future<void> _reloadPatient(int patientId) async {
    try {
      final data = await _circleRepo.fetchPatientToday(patientId);
      _patients[patientId] = Loadable(value: data, state: LoadState.ready);
      _notify();
    } on ApiException {
      // Diabaikan; data lama tetap tampil.
    }
  }

  // ------------------------------------------------------ WebSocket

  /// WebSocket: dengarkan channel semua circle saya (feed, anggota baru,
  /// colek) agar toast colek muncul di layar mana pun.
  void _syncCircleChannels() {
    final ids = {for (final c in _circles) c.id};
    for (final id in [..._circleListeners.keys]) {
      if (!ids.contains(id)) _circleListeners.remove(id)!.cancel();
    }
    for (final id in ids) {
      _circleListeners.putIfAbsent(
        id,
        () => _realtime.listen('circle.$id', _onCircleEvent),
      );
    }
  }

  /// WebSocket: event di channel `circle.{id}` dari HP anggota lain.
  void _onCircleEvent(RealtimeEvent event) {
    final circleId = event.data['circle_id'];
    if (circleId is! int) return;
    try {
      switch (event.name) {
        case 'ActivityCreated':
          _insertActivity(circleId, CircleActivity.fromJson(event.data));
        case 'MemberJoined':
          // Daftar anggota (dan jumlahnya di daftar circle) dimuat ulang.
          if (_details[circleId]?.value != null) {
            unawaited(_reloadDetail(circleId));
          }
        case 'NudgeSent':
          if (event.data['to_user_id'] == _userId) {
            _nudgeAlerts.add(NudgeAlert.fromJson(event.data));
          }
      }
    } on Object catch (e) {
      debugPrint('Realtime: event ${event.name} tidak terbaca: $e');
    }
  }

  /// Feed bertambah di paling atas (tanpa duplikat jika sudah dimuat REST).
  void _insertActivity(int circleId, CircleActivity activity) {
    final current = _feeds[circleId];
    if (current == null || current.any((a) => a.id == activity.id)) return;
    _liveActivityIds.add(activity.id);
    _feeds[circleId] = [activity, ...current]
      ..sort((a, b) => b.id.compareTo(a.id));
    _notify();
  }

  /// WebSocket: leaderboard terbaru dari server (`LeaderboardUpdated`).
  void _onChallengeEvent(RealtimeEvent event) {
    if (event.name != 'LeaderboardUpdated') return;
    final challengeId = event.data['challenge_id'];
    final board = _leaderboards[challengeId]?.value;
    if (challengeId is! int || board == null) return;
    try {
      final entries = [
        for (final e in event.data['entries'] as List)
          LeaderboardEntry.fromJson({
            ...e as Map<String, dynamic>,
            // Satu siaran untuk semua HP: baris "saya" ditandai di sini.
            'is_me': e['user_id'] == _userId,
          }),
      ];
      final before = {
        for (final e in board.entries) e.userId: (e.rank, e.totalProgress),
      };
      _leaderboardRevisions[challengeId] = leaderboardRevision(challengeId) + 1;
      _leaderboardChanges[challengeId] = {
        for (final e in entries)
          if (before[e.userId] != (e.rank, e.totalProgress)) e.userId,
      };
      _leaderboards[challengeId] = Loadable(
        value: Leaderboard(challenge: board.challenge, entries: entries),
        state: LoadState.ready,
      );
      _notify();
    } on Object catch (e) {
      debugPrint('Realtime: leaderboard tidak terbaca: $e');
    }
  }

  /// WebSocket: status dosis berubah (`MedicationStatusChanged`).
  void _onPatientEvent(RealtimeEvent event) {
    if (event.name != 'MedicationStatusChanged') return;
    final patientId = event.data['patient_id'];
    final today = _patients[patientId]?.value;
    if (patientId is! int || today == null) return;
    try {
      final dose = MedicationDose.fromJson(
        event.data['dose'] as Map<String, dynamic>,
      );
      if (!today.doses.any((d) => d.id == dose.id)) {
        // Dosis baru (mis. obat baru ditambahkan): ambil ulang daftar lengkap.
        unawaited(_reloadPatient(patientId));
        return;
      }
      _liveDoseIds.add(dose.id);
      _patients[patientId] = Loadable(
        value: today.copyWith(
          doses: [
            for (final d in today.doses)
              if (d.id == dose.id) dose else d,
          ],
        ),
        state: LoadState.ready,
      );
      _notify();
    } on Object catch (e) {
      debugPrint('Realtime: status dosis tidak terbaca: $e');
    }
  }

  /// Koneksi pulih: ambil ulang data layar yang sedang didengarkan.
  void _refetchAfterReconnect() {
    for (final id in _circleListeners.keys) {
      if (_feeds.containsKey(id)) unawaited(_reloadFeed(id));
      if (_details[id]?.value != null) unawaited(_reloadDetail(id));
    }
    for (final id in _challengeWatchers.keys) {
      unawaited(_reloadLeaderboard(id).then((_) => _notify()));
    }
    for (final id in _patientWatchers.keys) {
      unawaited(_reloadPatient(id));
    }
  }

  void _cancelRealtime() {
    for (final listener in _circleListeners.values) {
      listener.cancel();
    }
    _circleListeners.clear();
    for (final listeners in [
      ..._challengeWatchers.values,
      ..._patientWatchers.values,
    ]) {
      for (final listener in listeners) {
        listener.cancel();
      }
    }
    _challengeWatchers.clear();
    _patientWatchers.clear();
  }

  void _reset() {
    _circles = const [];
    _state = LoadState.idle;
    _errorMessage = null;
    _selectedId = null;
    _sharedMetrics = null;
    _details.clear();
    _feeds.clear();
    _feedCursors.clear();
    _feedLoadingMore.clear();
    _challenges.clear();
    _leaderboards.clear();
    _patients.clear();
    _liveActivityIds.clear();
    _leaderboardChanges.clear();
    _leaderboardRevisions.clear();
    _liveDoseIds.clear();
    _cancelRealtime();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _cancelRealtime();
    for (final subscription in _realtimeSubscriptions) {
      unawaited(subscription.cancel());
    }
    unawaited(_nudgeAlerts.close());
    super.dispose();
  }
}
