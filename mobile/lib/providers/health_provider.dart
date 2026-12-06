import 'dart:async';

import 'package:flutter/material.dart';

import '../core/api_client.dart';
import '../core/date_utils.dart';
import '../core/health_score.dart';
import '../core/load_state.dart';
import '../core/prefs_service.dart';
import '../core/step_counter.dart';
import '../models/daily_goals.dart';
import '../models/daily_log.dart';
import '../repositories/health_repo.dart';
import 'auth_provider.dart';
import 'medication_provider.dart';
import 'settings_provider.dart';

enum SensorStatus { unknown, active, unavailable }

/// Provider (ChangeNotifier) #3 — catatan harian, langkah dari sensor, dan
/// perhitungan Skor Sehat (PRD M2 & M3).
///
/// Didaftarkan dengan ChangeNotifierProxyProvider3 sehingga ikut tahu saat
/// user berganti (AuthProvider), target berubah (SettingsProvider), dan obat
/// ditandai (MedicationProvider) → Skor Sehat langsung dihitung ulang.
class HealthProvider extends ChangeNotifier {
  HealthProvider({
    required this._repository,
    required this._prefs,
    this._stepCounter = const StepCounter(),
    this.syncInterval = const Duration(minutes: 15),
    this.scoreSaveDelay = const Duration(seconds: 2),
    this._clock = DateTime.now,
  });

  final HealthRepository _repository;
  final PrefsService _prefs;
  final StepCounter _stepCounter;
  final DateTime Function() _clock;

  /// Langkah dari sensor dikirim ke server tiap interval ini (PRD FR-3.1).
  final Duration syncInterval;

  /// Jeda sebelum Skor Sehat terbaru disimpan ke server (menggabungkan
  /// beberapa perubahan beruntun menjadi satu request).
  final Duration scoreSaveDelay;

  DailyGoals _goals = const DailyGoals();
  int _dosesTaken = 0;
  int _dosesTotal = 0;
  AuthProvider? _auth;
  int? _userId;

  DailyLog? _today;
  LoadState _todayState = LoadState.idle;

  DateTime _selectedDate = dateOnly(DateTime.now());
  DailyLog? _selected;
  LoadState _selectedState = LoadState.idle;

  List<DailyLog> _history = const [];
  LoadState _historyState = LoadState.idle;

  String? _errorMessage;
  bool _busy = false;
  bool _disposed = false;

  StreamSubscription<int>? _sensorSub;
  Timer? _syncTimer;
  Timer? _scoreTimer;
  int? _lastReading;
  int _pendingSteps = 0;
  SensorStatus _sensorStatus = SensorStatus.unknown;
  bool _weightSyncStarted = false;

  // ---------------------------------------------------------------- getter

  DailyGoals get goals => _goals;
  LoadState get todayState => _todayState;
  LoadState get selectedState => _selectedState;
  LoadState get historyState => _historyState;
  DateTime get selectedDate => _selectedDate;
  List<DailyLog> get history => _history;
  String? get errorMessage => _errorMessage;
  bool get isBusy => _busy;
  SensorStatus get sensorStatus => _sensorStatus;

  /// Langkah sensor yang belum terkirim ke server.
  int get pendingSteps => _pendingSteps;

  /// Catatan hari ini (+ langkah sensor yang belum tersinkron).
  DailyLog? get todayLog => _today == null ? null : _withPending(_today!);

  /// Catatan tanggal yang dipilih di layar Catat.
  DailyLog? get selectedLog {
    final log = _selected;
    if (log == null) return null;
    return isSameDay(log.date, _clock()) ? _withPending(log) : log;
  }

  bool get isTodaySelected => isSameDay(_selectedDate, _clock());

  /// Grafik 7 hari (PRD FR-2.3): 7 hari terakhir, lama → baru. Hari ini
  /// memakai catatan terkini (+ langkah sensor) & Skor Sehat yang dihitung di
  /// aplikasi; hari lain diambil dari riwayat server.
  List<DayStat> get lastSevenDays {
    final today = dateOnly(_clock());
    DailyLog? logOn(DateTime day) {
      for (final log in _history) {
        if (isSameDay(log.date, day)) return log;
      }
      return null;
    }

    return [
      for (var i = 6; i > 0; i--)
        switch (logOn(today.subtract(Duration(days: i)))) {
          final log? when log.hasData => DayStat(
            date: log.date,
            score: log.healthScore,
            steps: log.steps,
          ),
          _ => DayStat(date: today.subtract(Duration(days: i))),
        },
      _todayStat(today),
    ];
  }

  DayStat _todayStat(DateTime today) {
    final log = todayLog;
    final score = todayScore.total;
    return DayStat(
      date: today,
      score: score > 0 ? score : null,
      steps: log == null || !log.hasData ? null : log.steps,
    );
  }

  /// Skor Sehat hari ini, dihitung di aplikasi (PRD FR-2.2).
  HealthScore get todayScore {
    final log = todayLog ?? DailyLog.empty(_clock());
    return HealthScore.calculate(
      steps: log.steps,
      stepGoal: _goals.steps,
      waterMl: log.waterMl,
      waterGoalMl: _goals.waterMl,
      sleepMinutes: log.sleepMinutes,
      mood: log.mood,
      dosesTaken: _dosesTaken,
      dosesTotal: _dosesTotal,
    );
  }

  // --------------------------------------------------------- dependensi

  /// Dipanggil ProxyProvider setiap Auth/Settings/Medication berubah.
  void updateDependencies({
    required AuthProvider auth,
    required SettingsProvider settings,
    required MedicationProvider medications,
  }) {
    _auth = auth;
    _goals = settings.dailyGoals;
    final adherence = medications.adherence;
    _dosesTaken = adherence.taken;
    _dosesTotal = adherence.total;

    final userId = auth.isAuthenticated ? auth.user?.id : null;
    if (userId != _userId) {
      _userId = userId;
      if (userId == null) {
        _reset();
      } else {
        scheduleMicrotask(_onLogin);
      }
      return;
    }
    if (_todayState == LoadState.ready) _scheduleScoreSave();
  }

  Future<void> _onLogin() async {
    _selectedDate = dateOnly(_clock());
    await loadToday();
    _startSensor();
    // Riwayat untuk grafik 7 hari di Beranda.
    await loadHistory();
  }

  // --------------------------------------------------------------- muat

  /// CRUD Read: catatan hari ini.
  Future<void> loadToday() async {
    _todayState = LoadState.loading;
    _errorMessage = null;
    _notify();
    try {
      _today = await _repository.fetchLog(_clock());
      _todayState = LoadState.ready;
      if (isTodaySelected) {
        _selected = _today;
        _selectedState = LoadState.ready;
      }
      _notify();
      await _syncInitialWeight();
      _scheduleScoreSave();
    } on ApiException catch (e) {
      _errorMessage = e.message;
      _todayState = LoadState.error;
      _notify();
    }
  }

  /// Pilih tanggal di layar Catat (tidak boleh masa depan).
  Future<void> selectDate(DateTime date) async {
    final day = dateOnly(date);
    if (day.isAfter(dateOnly(_clock()))) return;
    _selectedDate = day;
    if (isTodaySelected && _today != null) {
      _selected = _today;
      _selectedState = LoadState.ready;
      _notify();
      return;
    }
    _selected = null;
    _selectedState = LoadState.loading;
    _notify();
    try {
      _selected = await _repository.fetchLog(day);
      _selectedState = LoadState.ready;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      _selectedState = LoadState.error;
    }
    _notify();
  }

  /// CRUD Read: riwayat N hari terakhir untuk layar Riwayat.
  Future<void> loadHistory({int days = 30}) async {
    _historyState = LoadState.loading;
    _notify();
    try {
      final to = dateOnly(_clock());
      _history = await _repository.fetchLogs(
        from: to.subtract(Duration(days: days - 1)),
        to: to,
      );
      _historyState = LoadState.ready;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      _historyState = LoadState.error;
    }
    _notify();
  }

  // ------------------------------------------------------------- aksi CRUD

  /// CRUD Create: tambah air (tombol cepat 150/250/500 ml).
  Future<bool> addWater(int ml) => _act(() async {
    final result = await _repository.addWater(_selectedDate, ml);
    final log = _selected ?? DailyLog.empty(_selectedDate);
    _applyLog(
      log.copyWith(
        waterMl: result.totalMl,
        waterEntries: [...log.waterEntries, result.entry],
      ),
    );
  });

  /// CRUD Delete: hapus input air yang salah.
  Future<bool> deleteWater(WaterEntry entry) => _act(() async {
    final total = await _repository.deleteWater(entry.id);
    final log = _selected ?? DailyLog.empty(_selectedDate);
    _applyLog(
      log.copyWith(
        waterMl: total,
        waterEntries: [
          for (final e in log.waterEntries)
            if (e.id != entry.id) e,
        ],
      ),
    );
  });

  /// CRUD Create/Update: jam tidur & bangun (durasi dihitung di server).
  Future<bool> saveSleep(TimeOfDay bedTime, TimeOfDay wakeTime) =>
      _saveFields({'bed_time': hhmm(bedTime), 'wake_time': hhmm(wakeTime)});

  /// CRUD Create/Update: berat badan.
  Future<bool> saveWeight(double kg) => _saveFields({'weight_kg': kg});

  /// CRUD Create/Update: mood, energi, dan catatan singkat.
  Future<bool> saveMood({required int mood, int? energy, String? note}) =>
      _saveFields({
        'mood': mood,
        'energy': energy,
        'note': (note?.trim().isEmpty ?? true) ? null : note!.trim(),
      });

  /// CRUD Update: ubah jumlah langkah secara manual (mis. di emulator).
  Future<bool> setSteps(int steps) {
    if (isTodaySelected) _pendingSteps = 0;
    return _saveFields({'steps': steps});
  }

  /// CRUD Delete: hapus seluruh catatan tanggal tertentu.
  Future<bool> deleteLog(DateTime date) => _act(() async {
    await _repository.deleteLog(date);
    final empty = DailyLog.empty(date);
    _history = [
      for (final log in _history)
        if (!isSameDay(log.date, date)) log,
    ];
    if (isSameDay(date, _clock())) _today = empty;
    if (isSameDay(date, _selectedDate)) _selected = empty;
  });

  void clearError() {
    _errorMessage = null;
    _notify();
  }

  Future<bool> _saveFields(Map<String, Object?> fields) => _act(
    () async => _applyLog(await _repository.saveLog(_selectedDate, fields)),
  );

  Future<bool> _act(Future<void> Function() action) async {
    if (_busy) return false;
    _busy = true;
    _errorMessage = null;
    _notify();
    try {
      await action();
      return true;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      return false;
    } finally {
      _busy = false;
      _notify();
    }
  }

  /// Terapkan hasil server ke tanggal terpilih, hari ini, dan riwayat.
  void _applyLog(DailyLog log) {
    if (isSameDay(log.date, _selectedDate)) _selected = log;
    if (isSameDay(log.date, _clock())) {
      _today = log;
      _scheduleScoreSave();
    }
    _history = [
      for (final h in _history)
        if (isSameDay(h.date, log.date)) log else h,
    ];
  }

  // ------------------------------------------------------- Skor Sehat

  /// Simpan skor ke server (agar bisa dilihat circle) setelah jeda singkat.
  void _scheduleScoreSave() {
    final today = _today;
    if (today == null || !today.hasData && _dosesTotal == 0) return;
    if (today.healthScore == todayScore.total) return;
    _scoreTimer?.cancel();
    _scoreTimer = Timer(scoreSaveDelay, _saveScore);
  }

  Future<void> _saveScore() async {
    final today = _today;
    if (today == null || _disposed) return;
    final score = todayScore.total;
    if (today.healthScore == score) return;
    try {
      final saved = await _repository.saveLog(today.date, {
        'health_score': score,
      });
      _applyLog(saved); // termasuk baris "Hari ini" di Riwayat
      _notify();
    } on ApiException {
      // Offline: dicoba lagi pada perubahan berikutnya.
    }
  }

  // ------------------------------------------------------- sensor langkah

  void _startSensor() {
    _sensorSub?.cancel();
    _lastReading = null;
    _sensorSub = _stepCounter.cumulativeSteps.listen(
      _onSensorReading,
      onError: (Object _) {
        _sensorStatus = SensorStatus.unavailable;
        _notify();
      },
      cancelOnError: true,
    );
    _syncTimer?.cancel();
    _syncTimer = Timer.periodic(syncInterval, (_) => flushSteps());
  }

  void _onSensorReading(int total) {
    _sensorStatus = SensorStatus.active;
    final last = _lastReading;
    _lastReading = total;
    // Bacaan pertama = titik awal; langkah sebelum aplikasi dibuka tidak dihitung.
    if (last == null) return _notify();
    final delta = total - last;
    // Selisih negatif = HP baru dinyalakan ulang; selisih sangat besar = anomali.
    if (delta <= 0 || delta > 20000) return;
    _pendingSteps += delta;
    _notify();
  }

  /// Kirim langkah sensor yang tertunda ke server. Dipanggil tiap 15 menit
  /// dan saat aplikasi ke latar belakang.
  Future<void> flushSteps() async {
    final today = _today;
    if (_pendingSteps <= 0 || today == null) return;
    final delta = _pendingSteps;
    _pendingSteps = 0;
    try {
      final log = await _repository.syncSteps(today.date, delta);
      _applyLog(log);
      // SharedPreferences: SIMPAN waktu sinkron langkah terakhir.
      await _prefs.saveLastStepSync(_clock());
      _notify();
    } on ApiException {
      _pendingSteps += delta; // gagal: dicoba lagi nanti
    }
  }

  DateTime? get lastStepSync => _prefs.lastStepSync;

  DailyLog _withPending(DailyLog log) =>
      _pendingSteps == 0 ? log : log.copyWith(steps: log.steps + _pendingSteps);

  // ------------------------------------------------ berat dari onboarding

  /// Berat badan dari onboarding (Fase 1, disimpan lokal) dikirim ke
  /// catatan hari ini satu kali, lalu dihapus dari cache.
  Future<void> _syncInitialWeight() async {
    final weight = _auth?.user?.initialWeightKg;
    if (weight == null || _weightSyncStarted) return;
    _weightSyncStarted = true;
    try {
      if (_today?.weightKg == null) {
        _applyLog(await _repository.saveLog(_clock(), {'weight_kg': weight}));
        _notify();
      }
      await _auth?.clearInitialWeight();
    } on ApiException {
      _weightSyncStarted = false;
    }
  }

  // ------------------------------------------------------------- umum

  void _reset() {
    _sensorSub?.cancel();
    _syncTimer?.cancel();
    _scoreTimer?.cancel();
    _sensorSub = null;
    _today = null;
    _selected = null;
    _history = const [];
    _todayState = LoadState.idle;
    _selectedState = LoadState.idle;
    _historyState = LoadState.idle;
    _pendingSteps = 0;
    _lastReading = null;
    _sensorStatus = SensorStatus.unknown;
    _weightSyncStarted = false;
    scheduleMicrotask(_notify);
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _sensorSub?.cancel();
    _syncTimer?.cancel();
    _scoreTimer?.cancel();
    super.dispose();
  }
}
