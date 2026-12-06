import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../core/api_client.dart';
import '../models/app_user.dart';

/// User menutup dialog pilih akun Google (bukan error).
class AuthCancelledException implements Exception {
  const AuthCancelledException();
}

/// Login gagal di sisi Google/Firebase, dengan pesan untuk pengguna.
class AuthException implements Exception {
  const AuthException(this.message);

  final String message;

  @override
  String toString() => 'AuthException: $message';
}

/// Hasil `POST /api/auth/firebase`.
class AuthSession {
  const AuthSession({
    required this.token,
    required this.user,
    required this.isNewUser,
  });

  factory AuthSession.fromJson(Map<String, dynamic> json) => AuthSession(
    token: json['token'] as String,
    user: AppUser.fromJson(json['user'] as Map<String, dynamic>),
    isNewUser: json['is_new_user'] as bool? ?? false,
  );

  final String token;
  final AppUser user;
  final bool isNewUser;
}

/// Repository autentikasi: Google Sign-In → Firebase Auth → token Sanctum.
class AuthRepository {
  AuthRepository(
    this._api, {
    FirebaseAuth? firebaseAuth,
    GoogleSignIn? googleSignIn,
  }) : _firebaseAuthOverride = firebaseAuth,
       _googleOverride = googleSignIn;

  final ApiClient _api;
  final FirebaseAuth? _firebaseAuthOverride;
  final GoogleSignIn? _googleOverride;
  Future<void>? _googleInit;

  FirebaseAuth get _firebaseAuth =>
      _firebaseAuthOverride ?? FirebaseAuth.instance;
  GoogleSignIn get _google => _googleOverride ?? GoogleSignIn.instance;

  /// Pasang/hapus token Sanctum di semua request berikutnya.
  set token(String? value) => _api.token = value;

  /// Callback saat server menolak token (401) → logout otomatis.
  set onUnauthorized(void Function()? callback) =>
      _api.onUnauthorized = callback;

  /// google_sign_in 7: `initialize()` wajib dipanggil sekali sebelum dipakai.
  /// Client ID dibaca otomatis dari android/app/google-services.json.
  Future<void> _ensureGoogleReady() => _googleInit ??= _google.initialize();

  /// Google Sign-In:
  /// 1. Tampilkan pilihan akun Google → dapat ID token Google.
  /// 2. Masuk ke Firebase Auth dengan token itu → dapat Firebase ID token.
  /// 3. Kirim Firebase ID token ke Laravel → server memverifikasi lalu
  ///    mengembalikan token Sanctum.
  Future<AuthSession> signInWithGoogle() async {
    await _ensureGoogleReady();

    final GoogleSignInAccount account;
    try {
      account = await _google.authenticate();
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled ||
          e.code == GoogleSignInExceptionCode.interrupted) {
        throw const AuthCancelledException();
      }
      // Kode & detail asli ikut ditampilkan agar mudah dicari penyebabnya.
      debugPrint('GoogleSignInException: $e');
      throw AuthException(
        '${_googleErrorMessage(e.code)}\n(kode: ${e.code.name}'
        '${e.description == null ? '' : ' — ${e.description}'})',
      );
    }

    final googleIdToken = account.authentication.idToken;
    if (googleIdToken == null) {
      throw const AuthException('Google tidak mengirim token login.');
    }

    final String? firebaseIdToken;
    try {
      final result = await _firebaseAuth.signInWithCredential(
        GoogleAuthProvider.credential(idToken: googleIdToken),
      );
      firebaseIdToken = await result.user?.getIdToken();
    } on FirebaseAuthException catch (e) {
      debugPrint('FirebaseAuthException: ${e.code} ${e.message}');
      throw AuthException(
        'Login Firebase gagal (kode: ${e.code}). '
        'Pastikan Google Sign-In aktif di Firebase Authentication.',
      );
    }
    if (firebaseIdToken == null) {
      throw const AuthException('Firebase tidak mengirim token login.');
    }

    final data = await _api.post(
      '/auth/firebase',
      body: {'id_token': firebaseIdToken, 'device_name': 'Android'},
    );
    return AuthSession.fromJson(data! as Map<String, dynamic>);
  }

  /// CRUD Read: `GET /api/me`.
  Future<AppUser> fetchMe() async {
    final data = await _api.get('/me');
    return AppUser.fromJson(data! as Map<String, dynamic>);
  }

  /// CRUD Update: `PUT /api/me` (data dasar dari onboarding/profil).
  Future<AppUser> updateProfile({
    String? name,
    DateTime? birthDate,
    Gender? gender,
    int? heightCm,
  }) async {
    final data = await _api.put(
      '/me',
      body: {
        'name': ?name,
        if (birthDate != null) 'birth_date': formatApiDate(birthDate),
        if (gender != null) 'gender': gender.apiValue,
        'height_cm': ?heightCm,
      },
    );
    return AppUser.fromJson(data! as Map<String, dynamic>);
  }

  /// Logout (PRD FR-1.5): cabut token Sanctum di server, lalu sign out
  /// dari Firebase & Google. Token FCM sudah dihapus lebih dulu oleh
  /// NotificationProvider (AuthProvider.addBeforeLogout).
  Future<void> signOut() async {
    try {
      await _api.post('/auth/logout');
    } on ApiException {
      // Token sudah tidak berlaku / sedang offline: tetap lanjut logout lokal.
    }
    await _firebaseAuth.signOut();
    await _ensureGoogleReady();
    await _google.signOut();
    _api.token = null;
  }

  static String _googleErrorMessage(GoogleSignInExceptionCode code) =>
      switch (code) {
        GoogleSignInExceptionCode.clientConfigurationError ||
        GoogleSignInExceptionCode.providerConfigurationError =>
          'Konfigurasi Google Sign-In belum benar. Cek SHA-1 dan '
              'google-services.json di Firebase.',
        GoogleSignInExceptionCode.uiUnavailable =>
          'Layar login Google tidak bisa dibuka. Coba lagi.',
        _ => 'Login Google gagal. Coba lagi.',
      };
}
