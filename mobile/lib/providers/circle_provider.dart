import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/api_client.dart';
import '../core/load_state.dart';
import '../models/challenge.dart';
import '../models/circle.dart';
import '../repositories/challenge_repo.dart';
import '../repositories/circle_repo.dart';
import 'auth_provider.dart';

/// Provider (ChangeNotifier) #5 — Health Circle: daftar circle, anggota &
/// data yang dibagikan, feed aktivitas, colek, pendamping, privasi berbagi,
/// serta tantangan & leaderboard.
///
/// Fase 3 memuat data saat layar dibuka dan lewat tarik-untuk-segarkan;
/// pembaruan realtime (WebSocket) menyusul di Fase 5.
class CircleProvider extends ChangeNotifier {
  CircleProvider({
    required CircleRepository circleRepository,
    required ChallengeRepository challengeRepository,
  }) : _circleRepo = circleRepository,
       _challengeRepo = challengeRepository;

  final CircleRepository _circleRepo;
  final ChallengeRepository _challengeRepo;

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
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
