import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/app_user.dart';
import '../models/daily_goals.dart';
import '../models/emergency_card.dart';
import '../models/fasting_mode.dart';

/// Daftar key SharedPreferences Healthify (PRD bagian 6).
abstract final class PrefKeys {
  static const authToken = 'auth_token';
  static const userProfile = 'user_profile';
  static const onboardingDone = 'onboarding_done';
  static const themeMode = 'theme_mode';
  static const dailyGoals = 'daily_goals';
  static const fastingMode = 'fasting_mode';
  static const emergencyCardCache = 'emergency_card_cache';
  static const lastStepSync = 'last_step_sync';

  /// Hanya key ini yang boleh dipakai (allowList SharedPreferencesWithCache).
  static const all = {
    authToken,
    userProfile,
    onboardingDone,
    themeMode,
    dailyGoals,
    fastingMode,
    emergencyCardCache,
    lastStepSync,
  };

  /// Key milik user yang dihapus saat logout. `theme_mode` tidak ikut:
  /// tema hanya dihapus lewat "Reset pengaturan" (PRD bagian 6).
  static const userScoped = {
    authToken,
    userProfile,
    onboardingDone,
    dailyGoals,
    fastingMode,
    emergencyCardCache,
    lastStepSync,
  };
}

/// SharedPreferences: satu-satunya pintu untuk SIMPAN, AMBIL, dan HAPUS
/// data lokal. Memakai `SharedPreferencesWithCache` (API baru pengganti
/// `SharedPreferences.getInstance()` yang akan deprecated): data dibaca
/// sekali ke memori saat aplikasi dibuka, jadi getter di bawah sinkron.
class PrefsService {
  PrefsService._(this._prefs);

  final SharedPreferencesWithCache _prefs;

  static Future<PrefsService> create() async {
    final prefs = await SharedPreferencesWithCache.create(
      cacheOptions: const SharedPreferencesWithCacheOptions(
        allowList: PrefKeys.all,
      ),
    );
    return PrefsService._(prefs);
  }

  // ---------- auth_token ----------

  /// AMBIL token Sanctum. `null` berarti belum login.
  String? get authToken => _prefs.getString(PrefKeys.authToken);

  /// SIMPAN token Sanctum setelah login berhasil.
  Future<void> saveAuthToken(String token) =>
      _prefs.setString(PrefKeys.authToken, token);

  // ---------- user_profile ----------

  /// AMBIL profil singkat user (JSON) untuk ditampilkan saat offline.
  AppUser? get userProfile {
    final raw = _prefs.getString(PrefKeys.userProfile);
    if (raw == null) return null;
    try {
      return AppUser.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } on Object {
      return null; // Data rusak/format lama: anggap tidak ada.
    }
  }

  /// SIMPAN profil user sebagai string JSON.
  Future<void> saveUserProfile(AppUser user) =>
      _prefs.setString(PrefKeys.userProfile, jsonEncode(user.toJson()));

  // ---------- onboarding_done ----------

  bool get onboardingDone => _prefs.getBool(PrefKeys.onboardingDone) ?? false;

  Future<void> setOnboardingDone(bool done) =>
      _prefs.setBool(PrefKeys.onboardingDone, done);

  // ---------- theme_mode ----------

  /// AMBIL tema: 'light' | 'dark' | 'system' (default).
  ThemeMode get themeMode => switch (_prefs.getString(PrefKeys.themeMode)) {
    'light' => ThemeMode.light,
    'dark' => ThemeMode.dark,
    _ => ThemeMode.system,
  };

  /// SIMPAN tema pilihan user.
  Future<void> saveThemeMode(ThemeMode mode) =>
      _prefs.setString(PrefKeys.themeMode, mode.name);

  // ---------- daily_goals ----------

  /// AMBIL target harian; pakai nilai default PRD jika belum pernah diatur.
  DailyGoals get dailyGoals {
    final raw = _prefs.getString(PrefKeys.dailyGoals);
    if (raw == null) return const DailyGoals();
    try {
      return DailyGoals.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } on Object {
      return const DailyGoals();
    }
  }

  /// SIMPAN target harian sebagai string JSON.
  Future<void> saveDailyGoals(DailyGoals goals) =>
      _prefs.setString(PrefKeys.dailyGoals, jsonEncode(goals.toJson()));

  // ---------- fasting_mode ----------

  /// AMBIL Mode Puasa (aktif, jam sahur, jam berbuka); default nonaktif.
  FastingMode get fastingMode {
    final raw = _prefs.getString(PrefKeys.fastingMode);
    if (raw == null) return const FastingMode();
    try {
      return FastingMode.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } on Object {
      return const FastingMode();
    }
  }

  /// SIMPAN Mode Puasa sebagai string JSON. Ikut dihapus saat logout
  /// ([clearUserData]) karena milik user yang sedang login.
  Future<void> saveFastingMode(FastingMode mode) =>
      _prefs.setString(PrefKeys.fastingMode, jsonEncode(mode.toJson()));

  // ---------- emergency_card_cache ----------

  /// AMBIL salinan Kartu Darurat untuk dibuka saat offline (PRD FR-8.2).
  EmergencyCard? get emergencyCardCache {
    final raw = _prefs.getString(PrefKeys.emergencyCardCache);
    if (raw == null) return null;
    try {
      return EmergencyCard.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } on Object {
      return null;
    }
  }

  /// SIMPAN salinan Kartu Darurat setiap berhasil diambil/disimpan ke server.
  Future<void> saveEmergencyCardCache(EmergencyCard card) =>
      _prefs.setString(PrefKeys.emergencyCardCache, jsonEncode(card.toJson()));

  /// HAPUS salinan Kartu Darurat (kartu dihapus di server).
  Future<void> clearEmergencyCardCache() =>
      _prefs.remove(PrefKeys.emergencyCardCache);

  // ---------- last_step_sync ----------

  /// AMBIL waktu sinkron langkah terakhir (epoch milidetik).
  DateTime? get lastStepSync {
    final epoch = _prefs.getInt(PrefKeys.lastStepSync);
    return epoch == null ? null : DateTime.fromMillisecondsSinceEpoch(epoch);
  }

  /// SIMPAN waktu sinkron langkah terakhir.
  Future<void> saveLastStepSync(DateTime time) =>
      _prefs.setInt(PrefKeys.lastStepSync, time.millisecondsSinceEpoch);

  // ---------- hapus ----------

  /// HAPUS semua key milik user. Dipanggil saat logout (PRD FR-1.5).
  Future<void> clearUserData() async {
    for (final key in PrefKeys.userScoped) {
      await _prefs.remove(key);
    }
  }

  /// HAPUS pengaturan tampilan ("Reset pengaturan" di Profil).
  Future<void> resetSettings() => _prefs.remove(PrefKeys.themeMode);

  /// Key yang sedang tersimpan (untuk layar debug & tes).
  Set<String> get storedKeys => _prefs.keys;
}
