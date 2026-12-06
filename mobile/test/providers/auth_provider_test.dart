import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healthify/core/prefs_service.dart';
import 'package:healthify/models/app_user.dart';
import 'package:healthify/providers/auth_provider.dart';
import 'package:healthify/repositories/auth_repo.dart';

import '../helpers/fakes.dart';

void main() {
  late FakeAuthRepository repo;

  setUp(() => repo = FakeAuthRepository());

  AuthProvider build(PrefsService prefs) => AuthProvider(
    repository: repo,
    prefs: prefs,
    splashMinDuration: Duration.zero,
  );

  group('init (Splash)', () {
    test('tanpa token → belum login', () async {
      final auth = build(await createTestPrefs());

      await auth.init();

      expect(auth.status, AuthStatus.unauthenticated);
      expect(repo.currentToken, isNull);
    });

    test(
      'ada token → langsung masuk memakai cache, lalu profil diperbarui',
      () async {
        final prefs = await createTestPrefs();
        await prefs.saveAuthToken('1|lama');
        await prefs.saveUserProfile(testUser(name: 'Nama Lama'));
        await prefs.setOnboardingDone(true);
        repo.me = testUser(name: 'Nama Baru', profileCompleted: true);
        final auth = build(prefs);

        await auth.init();

        expect(auth.status, AuthStatus.authenticated);
        expect(auth.onboardingDone, isTrue);
        expect(repo.currentToken, '1|lama');

        await Future<void>.delayed(
          Duration.zero,
        ); // refreshProfile di belakang layar
        expect(auth.user?.name, 'Nama Baru');
        expect(prefs.userProfile?.name, 'Nama Baru');
      },
    );

    test('offline saat dibuka → tetap masuk dengan profil cache', () async {
      final prefs = await createTestPrefs();
      await prefs.saveAuthToken('1|lama');
      await prefs.saveUserProfile(testUser(name: 'Dari Cache'));
      repo.fetchMeError = offlineError;
      final auth = build(prefs);

      await auth.init();
      await Future<void>.delayed(Duration.zero);

      expect(auth.status, AuthStatus.authenticated);
      expect(auth.user?.name, 'Dari Cache');
    });
  });

  group('login Google', () {
    test('user baru: token & profil disimpan, wajib onboarding', () async {
      final prefs = await createTestPrefs();
      final auth = build(prefs);
      await auth.init();

      final ok = await auth.signInWithGoogle();

      expect(ok, isTrue);
      expect(auth.status, AuthStatus.authenticated);
      expect(auth.onboardingDone, isFalse);
      expect(prefs.authToken, 'token-baru');
      expect(prefs.userProfile?.email, 'sari@example.com');
      expect(repo.currentToken, 'token-baru');
    });

    test('user lama dengan profil lengkap langsung ke Beranda', () async {
      repo.session = AuthSession(
        token: 't',
        user: testUser(profileCompleted: true),
        isNewUser: false,
      );
      final prefs = await createTestPrefs();
      final auth = build(prefs);

      await auth.signInWithGoogle();

      expect(auth.onboardingDone, isTrue);
      expect(prefs.onboardingDone, isTrue);
    });

    test('dibatalkan user → tidak ada pesan error', () async {
      repo.signInError = const AuthCancelledException();
      final auth = build(await createTestPrefs());

      final ok = await auth.signInWithGoogle();

      expect(ok, isFalse);
      expect(auth.errorMessage, isNull);
      expect(auth.isBusy, isFalse);
    });

    test(
      'gagal → pesan error ditampilkan, tidak ada token tersimpan',
      () async {
        repo.signInError = const AuthException(
          'Konfigurasi Google Sign-In belum benar.',
        );
        final prefs = await createTestPrefs();
        final auth = build(prefs);

        final ok = await auth.signInWithGoogle();

        expect(ok, isFalse);
        expect(auth.errorMessage, 'Konfigurasi Google Sign-In belum benar.');
        expect(prefs.authToken, isNull);
      },
    );
  });

  test('onboarding: data dasar dikirim, berat badan disimpan lokal', () async {
    final prefs = await createTestPrefs();
    final auth = build(prefs);
    await auth.signInWithGoogle();

    final ok = await auth.saveBasicProfile(
      birthDate: DateTime(1972, 8, 17),
      gender: Gender.female,
      heightCm: 158,
      weightKg: 62.5,
    );
    await auth.completeOnboarding();

    expect(ok, isTrue);
    expect(repo.lastProfileUpdate, {
      'birth_date': DateTime(1972, 8, 17),
      'gender': Gender.female,
      'height_cm': 158,
    });
    expect(auth.user?.profileCompleted, isTrue);
    expect(prefs.userProfile?.initialWeightKg, 62.5);
    expect(auth.onboardingDone, isTrue);
    expect(prefs.onboardingDone, isTrue);
  });

  test('logout: sign out repository & hapus data lokal user', () async {
    final prefs = await createTestPrefs();
    final auth = build(prefs);
    await auth.signInWithGoogle();
    await prefs.saveThemeMode(ThemeMode.dark);

    await auth.logout();

    expect(repo.signOutCalls, 1);
    expect(auth.status, AuthStatus.unauthenticated);
    expect(auth.user, isNull);
    expect(prefs.authToken, isNull);
    expect(prefs.userProfile, isNull);
    expect(prefs.storedKeys, {PrefKeys.themeMode});
  });

  test('server menolak token (401) → otomatis logout', () async {
    final prefs = await createTestPrefs();
    final auth = build(prefs);
    await auth.signInWithGoogle();

    repo.simulateUnauthorized();
    await Future<void>.delayed(Duration.zero);

    expect(auth.status, AuthStatus.unauthenticated);
    expect(auth.errorMessage, 'Sesi berakhir. Silakan masuk lagi.');
    expect(prefs.authToken, isNull);
  });
}
