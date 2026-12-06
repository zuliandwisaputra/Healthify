import 'dart:async';

import 'package:flutter/material.dart';

import '../core/api_client.dart';
import '../core/prefs_service.dart';
import '../models/daily_goals.dart';
import '../models/fasting_mode.dart';
import '../repositories/settings_repo.dart';
import 'auth_provider.dart';

/// Provider (ChangeNotifier) #2 — pengaturan tema, target harian, dan
/// Mode Puasa.
///
/// Tema hanya disimpan di SharedPreferences. Target harian & Mode Puasa
/// disimpan di SharedPreferences (agar langsung tersedia saat aplikasi
/// dibuka) dan disinkron ke server (`user_settings`) agar dipakai scheduler
/// (pengingat minum N3) & circle.
///
/// Didaftarkan dengan ChangeNotifierProxyProvider agar ikut memuat ulang
/// data saat AuthProvider berganti user (login/logout).
class SettingsProvider extends ChangeNotifier {
  SettingsProvider(this._prefs, {this._repository})
    : _themeMode = _prefs.themeMode,
      _dailyGoals = _prefs.dailyGoals,
      _fasting = _prefs.fastingMode;

  final PrefsService _prefs;
  final SettingsRepository? _repository;

  ThemeMode _themeMode;
  DailyGoals _dailyGoals;
  FastingMode _fasting;
  int? _userId;
  bool _disposed = false;

  ThemeMode get themeMode => _themeMode;
  DailyGoals get dailyGoals => _dailyGoals;
  FastingMode get fastingMode => _fasting;

  /// SharedPreferences: AMBIL daftar key yang sedang tersimpan
  /// (ditampilkan di Profil sebagai bukti simpan/hapus untuk laporan).
  List<String> get storedKeys => _prefs.storedKeys.toList()..sort();

  /// Dipanggil ProxyProvider setiap AuthProvider berubah.
  void updateAuth(AuthProvider auth) {
    final userId = auth.isAuthenticated ? auth.user?.id : null;
    if (userId == _userId) return;
    _userId = userId;
    // SharedPreferences: AMBIL ulang; setelah logout target & Mode Puasa
    // kembali default (key-nya sudah dihapus).
    _themeMode = _prefs.themeMode;
    _dailyGoals = _prefs.dailyGoals;
    _fasting = _prefs.fastingMode;
    // Ditunda ke microtask: ProxyProvider memanggil ini saat proses build.
    scheduleMicrotask(() {
      _notify();
      if (userId != null) syncWithServer();
    });
  }

  /// Sinkron target harian & Mode Puasa dengan server (CRUD Read).
  /// - Diatur di HP (onboarding/offline) tetapi server masih default
  ///   → kirim nilai HP ke server.
  /// - Selain itu, nilai server yang dipakai (mis. login di HP baru).
  Future<void> syncWithServer() async {
    final repository = _repository;
    if (repository == null) return;
    try {
      final server = await repository.fetchSettings();
      final stored = _prefs.storedKeys;
      var changed = false;

      if (_shouldUpload(
        hasLocal: stored.contains(PrefKeys.dailyGoals),
        local: _dailyGoals,
        server: server.goals,
        serverDefault: const DailyGoals(),
      )) {
        await repository.saveGoals(_dailyGoals);
      } else if (server.goals != _dailyGoals) {
        _dailyGoals = server.goals;
        await _prefs.saveDailyGoals(server.goals);
        changed = true;
      }

      if (_shouldUpload(
        hasLocal: stored.contains(PrefKeys.fastingMode),
        local: _fasting,
        server: server.fasting,
        serverDefault: const FastingMode(),
      )) {
        await repository.saveFasting(_fasting);
      } else if (server.fasting != _fasting) {
        _fasting = server.fasting;
        await _prefs.saveFastingMode(server.fasting);
        changed = true;
      }
      if (changed) _notify();
    } on ApiException {
      // Offline: tetap pakai nilai dari SharedPreferences.
    }
  }

  /// Nilai HP dikirim jika pernah diatur di HP, berbeda, dan server masih
  /// bawaan (belum pernah diatur dari HP mana pun).
  static bool _shouldUpload<T>({
    required bool hasLocal,
    required T local,
    required T server,
    required T serverDefault,
  }) => hasLocal && local != server && server == serverDefault;

  /// SharedPreferences: SIMPAN tema (terang/gelap/sistem).
  Future<void> setThemeMode(ThemeMode mode) async {
    if (mode == _themeMode) return;
    _themeMode = mode;
    _notify();
    await _prefs.saveThemeMode(mode);
  }

  /// SharedPreferences: SIMPAN target harian, lalu kirim ke server.
  /// Mengembalikan `false` jika server gagal (target lokal tetap tersimpan).
  Future<bool> setDailyGoals(DailyGoals goals) async {
    if (goals == _dailyGoals) return true;
    _dailyGoals = goals;
    _notify();
    await _prefs.saveDailyGoals(goals);
    if (_repository == null || _userId == null) return true;
    try {
      await _repository.saveGoals(goals);
      return true;
    } on ApiException {
      return false;
    }
  }

  /// Mode Puasa: SIMPAN ke SharedPreferences, lalu kirim ke server
  /// (`PUT /settings`) agar pengingat minum ikut jam berbuka–sahur.
  /// Mengembalikan `false` jika server gagal (pengaturan lokal tetap tersimpan
  /// dan dikirim ulang saat sinkron berikutnya).
  Future<bool> setFastingMode(FastingMode mode) async {
    if (mode == _fasting) return true;
    _fasting = mode;
    _notify();
    await _prefs.saveFastingMode(mode);
    if (_repository == null || _userId == null) return true;
    try {
      await _repository.saveFasting(mode);
      return true;
    } on ApiException {
      return false;
    }
  }

  /// SharedPreferences: HAPUS pengaturan tampilan → kembali ke tema sistem.
  Future<void> resetSettings() async {
    await _prefs.resetSettings();
    _themeMode = _prefs.themeMode;
    _notify();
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
