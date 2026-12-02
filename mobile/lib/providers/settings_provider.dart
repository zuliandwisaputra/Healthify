import 'dart:async';

import 'package:flutter/material.dart';

import '../core/prefs_service.dart';
import '../models/daily_goals.dart';
import 'auth_provider.dart';

/// Provider (ChangeNotifier) #2 — pengaturan tema & target harian yang
/// dibaca/ditulis ke SharedPreferences. Mode Puasa & satuan menyusul (Fase 6).
///
/// Didaftarkan dengan ChangeNotifierProxyProvider agar ikut memuat ulang
/// data saat AuthProvider berganti user (login/logout).
class SettingsProvider extends ChangeNotifier {
  SettingsProvider(this._prefs)
    : _themeMode = _prefs.themeMode,
      _dailyGoals = _prefs.dailyGoals;

  final PrefsService _prefs;

  ThemeMode _themeMode;
  DailyGoals _dailyGoals;
  int? _userId;
  bool _disposed = false;

  ThemeMode get themeMode => _themeMode;
  DailyGoals get dailyGoals => _dailyGoals;

  /// SharedPreferences: AMBIL daftar key yang sedang tersimpan
  /// (ditampilkan di Profil sebagai bukti simpan/hapus untuk laporan).
  List<String> get storedKeys => _prefs.storedKeys.toList()..sort();

  /// Dipanggil ProxyProvider setiap AuthProvider berubah.
  void updateAuth(AuthProvider auth) {
    final userId = auth.user?.id;
    if (userId == _userId) return;
    _userId = userId;
    // SharedPreferences: AMBIL ulang; setelah logout target kembali default.
    _themeMode = _prefs.themeMode;
    _dailyGoals = _prefs.dailyGoals;
    // Ditunda ke microtask: ProxyProvider memanggil ini saat proses build.
    scheduleMicrotask(() {
      if (!_disposed) notifyListeners();
    });
  }

  /// SharedPreferences: SIMPAN tema (terang/gelap/sistem).
  Future<void> setThemeMode(ThemeMode mode) async {
    if (mode == _themeMode) return;
    _themeMode = mode;
    notifyListeners();
    await _prefs.saveThemeMode(mode);
  }

  /// SharedPreferences: SIMPAN target harian.
  Future<void> setDailyGoals(DailyGoals goals) async {
    if (goals == _dailyGoals) return;
    _dailyGoals = goals;
    notifyListeners();
    await _prefs.saveDailyGoals(goals);
  }

  /// SharedPreferences: HAPUS pengaturan tampilan → kembali ke tema sistem.
  Future<void> resetSettings() async {
    await _prefs.resetSettings();
    _themeMode = _prefs.themeMode;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
