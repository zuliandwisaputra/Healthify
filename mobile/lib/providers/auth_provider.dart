import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/api_client.dart';
import '../core/prefs_service.dart';
import '../models/app_user.dart';
import '../repositories/auth_repo.dart';

enum AuthStatus {
  /// Splash: sedang membaca token dari SharedPreferences.
  unknown,
  unauthenticated,
  authenticated,
}

/// Provider (ChangeNotifier) #1 — status login, user aktif, login/logout
/// Google, dan token. Router mendengarkan provider ini untuk guard rute.
class AuthProvider extends ChangeNotifier {
  AuthProvider({
    required this._repository,
    required this._prefs,
    this.splashMinDuration = const Duration(milliseconds: 800),
  }) {
    _repository.onUnauthorized = _onTokenRejected;
  }

  final AuthRepository _repository;
  final PrefsService _prefs;

  /// Splash ditampilkan minimal selama ini agar tidak sekadar berkedip.
  final Duration splashMinDuration;

  /// Dijalankan sebelum token Sanctum dicabut saat logout, mis. menghapus
  /// alamat FCM HP ini di server (NotificationProvider).
  final List<Future<void> Function()> _beforeLogout = [];

  AuthStatus _status = AuthStatus.unknown;
  AppUser? _user;
  bool _onboardingDone = false;
  bool _busy = false;
  String? _errorMessage;

  AuthStatus get status => _status;
  AppUser? get user => _user;
  bool get isAuthenticated => _status == AuthStatus.authenticated;
  bool get onboardingDone => _onboardingDone;
  bool get isBusy => _busy;
  String? get errorMessage => _errorMessage;

  /// Dipanggil sekali saat aplikasi dibuka (layar Splash).
  /// SharedPreferences: AMBIL token → jika ada, langsung masuk tanpa login ulang.
  Future<void> init() async {
    await Future<void>.delayed(splashMinDuration);

    final token = _prefs.authToken;
    if (token == null) {
      _status = AuthStatus.unauthenticated;
      notifyListeners();
      return;
    }

    _repository.token = token;
    _user = _prefs.userProfile;
    _onboardingDone = _prefs.onboardingDone;
    _status = AuthStatus.authenticated;
    notifyListeners();

    // Perbarui profil dari server di belakang layar; jika offline, pakai cache.
    unawaited(refreshProfile());
  }

  /// CRUD Read: ambil profil terbaru dari server lalu simpan ke cache lokal.
  Future<void> refreshProfile() async {
    if (!isAuthenticated) return;
    try {
      await _saveUser(await _repository.fetchMe());
      notifyListeners();
    } on ApiException {
      // Offline atau server mati: tetap pakai profil dari SharedPreferences.
      // 401 sudah ditangani _onTokenRejected.
    }
  }

  /// Tombol "Masuk dengan Google". Mengembalikan `true` jika berhasil.
  Future<bool> signInWithGoogle() async {
    if (_busy) return false;
    _setBusy(true, clearError: true);
    try {
      final session = await _repository.signInWithGoogle();

      // SharedPreferences: SIMPAN token Sanctum & profil setelah login berhasil.
      await _prefs.saveAuthToken(session.token);
      _repository.token = session.token;
      await _saveUser(session.user);

      // User lama yang profilnya sudah lengkap tidak perlu onboarding lagi.
      _onboardingDone = session.user.profileCompleted;
      await _prefs.setOnboardingDone(_onboardingDone);

      _status = AuthStatus.authenticated;
      return true;
    } on AuthCancelledException {
      return false;
    } on AuthException catch (e) {
      _errorMessage = e.message;
      return false;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      return false;
    } finally {
      _setBusy(false);
    }
  }

  /// Onboarding langkah 1 selesai: kirim data dasar ke server (CRUD Update).
  /// Berat badan disimpan lokal dulu (lihat [AppUser.initialWeightKg]).
  Future<bool> saveBasicProfile({
    required DateTime birthDate,
    required Gender gender,
    required int heightCm,
    double? weightKg,
  }) async {
    if (_busy) return false;
    _setBusy(true, clearError: true);
    try {
      final updated = await _repository.updateProfile(
        birthDate: birthDate,
        gender: gender,
        heightCm: heightCm,
      );
      await _saveUser(updated.copyWith(initialWeightKg: weightKg));
      return true;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      return false;
    } finally {
      _setBusy(false);
    }
  }

  /// Profil (S14): ubah nama & data dasar → `PUT /api/me` (CRUD Update).
  Future<bool> updateProfile({
    required String name,
    required DateTime birthDate,
    required Gender gender,
    required int heightCm,
  }) async {
    if (_busy) return false;
    _setBusy(true, clearError: true);
    try {
      await _saveUser(
        await _repository.updateProfile(
          name: name,
          birthDate: birthDate,
          gender: gender,
          heightCm: heightCm,
        ),
      );
      return true;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      return false;
    } finally {
      _setBusy(false);
    }
  }

  /// Berat badan onboarding sudah dikirim ke `daily_logs` (oleh HealthProvider)
  /// → hapus dari cache profil lokal.
  Future<void> clearInitialWeight() async {
    final user = _user;
    if (user?.initialWeightKg == null) return;
    _user = user!.copyWith(clearInitialWeight: true);
    await _prefs.saveUserProfile(_user!);
  }

  /// Onboarding langkah terakhir selesai → buka Beranda.
  Future<void> completeOnboarding() async {
    _onboardingDone = true;
    await _prefs.setOnboardingDone(true);
    notifyListeners();
  }

  /// Daftarkan langkah yang harus jalan sebelum logout (selagi token masih berlaku).
  void addBeforeLogout(Future<void> Function() callback) =>
      _beforeLogout.add(callback);

  /// Logout (PRD FR-1.5): hapus token FCM di server, sign out Google +
  /// Firebase, cabut token di server, lalu HAPUS semua key SharedPreferences.
  Future<void> logout() async {
    if (_busy) return;
    _setBusy(true, clearError: true);
    try {
      for (final callback in _beforeLogout) {
        try {
          await callback().timeout(const Duration(seconds: 5));
        } on Object {
          // Offline/gagal: jangan menahan logout.
        }
      }
      await _repository.signOut();
    } on Object {
      // Gagal sign out dari Google/Firebase tidak boleh menahan logout lokal.
    } finally {
      await _clearSession();
      _busy = false;
      notifyListeners();
    }
  }

  void clearError() {
    if (_errorMessage == null) return;
    _errorMessage = null;
    notifyListeners();
  }

  Future<void> _saveUser(AppUser user) async {
    // Pertahankan berat awal yang hanya ada di cache lokal.
    final merged = user.initialWeightKg == null
        ? user.copyWith(initialWeightKg: _user?.initialWeightKg)
        : user;
    _user = merged;
    await _prefs.saveUserProfile(merged);
  }

  Future<void> _clearSession() async {
    // SharedPreferences: HAPUS token, profil, onboarding, target, cache.
    await _prefs.clearUserData();
    _repository.token = null;
    _user = null;
    _onboardingDone = false;
    _status = AuthStatus.unauthenticated;
  }

  /// Server membalas 401 (token dicabut/kedaluwarsa) → logout lokal.
  void _onTokenRejected() {
    if (!isAuthenticated) return;
    _errorMessage = 'Sesi berakhir. Silakan masuk lagi.';
    unawaited(_clearSession().then((_) => notifyListeners()));
  }

  void _setBusy(bool value, {bool clearError = false}) {
    _busy = value;
    if (clearError) _errorMessage = null;
    notifyListeners();
  }
}
