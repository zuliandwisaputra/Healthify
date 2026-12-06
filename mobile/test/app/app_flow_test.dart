import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healthify/core/permission_service.dart';
import 'package:healthify/core/prefs_service.dart';
import 'package:healthify/main.dart';
import 'package:healthify/models/app_user.dart';
import 'package:healthify/models/server_status.dart';
import 'package:healthify/repositories/auth_repo.dart';
import 'package:healthify/repositories/system_repo.dart';

import '../helpers/fakes.dart';

class _FakeSystemRepository implements SystemRepository {
  @override
  String get baseUrl => 'http://test/api';

  @override
  Future<ServerStatus> ping() async => ServerStatus(
    app: 'Healthify',
    laravelVersion: '13',
    serverTime: DateTime.utc(2026),
  );
}

Future<void> _pumpApp(
  WidgetTester tester, {
  required PrefsService prefs,
  required FakeAuthRepository repo,
  FakePermissionService? permissions,
  FakeHealthRepository? health,
  FakeMedicationRepository? medications,
}) async {
  usePhoneScreen(tester);

  await tester.pumpWidget(
    HealthifyApp(
      prefs: prefs,
      authRepository: repo,
      systemRepository: _FakeSystemRepository(),
      healthRepository: health ?? FakeHealthRepository(),
      settingsRepository: FakeSettingsRepository(),
      medicationRepository: medications ?? FakeMedicationRepository(),
      emergencyRepository: FakeEmergencyRepository(),
      circleRepository: FakeCircleRepository(),
      challengeRepository: FakeChallengeRepository(),
      permissionService: permissions ?? FakePermissionService(),
      stepCounter: FakeStepCounter(),
      notificationRepository: FakeNotificationRepository(),
      pushService: FakePushService(),
      splashMinDuration: Duration.zero,
    ),
  );
  await tester.pumpAndSettle();
}

/// Simpan sesi login lengkap di SharedPreferences (seperti setelah login).
Future<PrefsService> _loggedInPrefs({bool onboardingDone = true}) async {
  final prefs = await createTestPrefs();
  await prefs.saveAuthToken('1|token');
  await prefs.saveUserProfile(
    testUser(
      profileCompleted: onboardingDone,
      birthDate: DateTime(1972, 8, 17),
    ),
  );
  await prefs.setOnboardingDone(onboardingDone);
  return prefs;
}

/// User yang sudah login tetapi onboarding belum selesai (data server sama
/// dengan cache lokal: tanggal lahir sudah ada, tinggi belum).
final _halfwayUser = testUser(birthDate: DateTime(1972, 8, 17));

void main() {
  testWidgets('dibuka pertama kali → Login; login berhasil → Onboarding', (
    tester,
  ) async {
    final prefs = await createTestPrefs();
    final repo = FakeAuthRepository();
    await _pumpApp(tester, prefs: prefs, repo: repo);

    expect(find.text('Masuk dengan Google'), findsOneWidget);

    await tester.tap(find.text('Masuk dengan Google'));
    await tester.pumpAndSettle();

    expect(repo.signInCalls, 1);
    expect(find.text('Langkah 1 dari 3'), findsOneWidget);
    expect(find.text('Kenalan dulu, yuk'), findsOneWidget);
  });

  testWidgets('login gagal menampilkan pesan error', (tester) async {
    final repo = FakeAuthRepository()
      ..signInError = const AuthException('Login Google gagal. Coba lagi.');
    await _pumpApp(tester, prefs: await createTestPrefs(), repo: repo);

    await tester.tap(find.text('Masuk dengan Google'));
    await tester.pumpAndSettle();

    expect(find.text('Login Google gagal. Coba lagi.'), findsOneWidget);
    expect(find.text('Masuk dengan Google'), findsOneWidget);

    // Dari layar Login bisa langsung cek koneksi server (tanpa login).
    await tester.tap(find.text('Cek koneksi server'));
    await tester.pumpAndSettle();
    expect(find.text('API: http://test/api'), findsOneWidget);
    expect(find.text('Terhubung ke server'), findsOneWidget);
  });

  testWidgets('token tersimpan → langsung ke Beranda tanpa login ulang', (
    tester,
  ) async {
    final repo = FakeAuthRepository();
    await _pumpApp(tester, prefs: await _loggedInPrefs(), repo: repo);

    expect(find.text('Halo, Sari!'), findsOneWidget);
    expect(find.text('Beranda'), findsOneWidget);
    expect(repo.signInCalls, 0);
    expect(repo.currentToken, '1|token');
  });

  testWidgets('onboarding: validasi langkah 1 sebelum dikirim', (tester) async {
    final prefs = await createTestPrefs();
    await prefs.saveAuthToken('1|token');
    await prefs.saveUserProfile(testUser());
    final repo = FakeAuthRepository();
    await _pumpApp(tester, prefs: prefs, repo: repo);

    await tester.tap(find.text('Lanjut'));
    await tester.pumpAndSettle();

    expect(find.text('Tanggal lahir wajib diisi.'), findsOneWidget);
    expect(find.text('Pilih jenis kelamin.'), findsOneWidget);
    expect(find.text('Tinggi badan wajib diisi.'), findsOneWidget);
    expect(repo.lastProfileUpdate, isNull);
  });

  testWidgets('onboarding 3 langkah sampai Beranda', (tester) async {
    final prefs = await _loggedInPrefs(onboardingDone: false);
    final repo = FakeAuthRepository(me: _halfwayUser);
    final permissions = FakePermissionService();
    await _pumpApp(tester, prefs: prefs, repo: repo, permissions: permissions);

    // Langkah 1 (tanggal lahir sudah terisi dari profil).
    await tester.tap(find.text('Perempuan'));
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Contoh: 165'),
      '158',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Contoh: 60'),
      '62,5',
    );
    await tester.tap(find.text('Lanjut'));
    await tester.pumpAndSettle();

    expect(repo.lastProfileUpdate?['height_cm'], 158);
    expect(repo.lastProfileUpdate?['gender'], Gender.female);
    expect(prefs.userProfile?.initialWeightKg, 62.5);

    // Langkah 2: naikkan target langkah 1x (+500).
    expect(find.text('Langkah 2 dari 3'), findsOneWidget);
    await tester.tap(find.byTooltip('Tambah Langkah'));
    await tester.pump();
    expect(find.text('8.500 langkah'), findsOneWidget);
    await tester.tap(find.text('Lanjut'));
    await tester.pumpAndSettle();

    expect(prefs.dailyGoals.steps, 8500);

    // Langkah 3: izinkan notifikasi lalu mulai.
    expect(find.text('Langkah 3 dari 3'), findsOneWidget);
    await tester.tap(find.text('Izinkan').first);
    await tester.pumpAndSettle();
    expect(permissions.requested, [AppPermission.notification]);
    expect(find.text('Sudah diizinkan'), findsOneWidget);

    await tester.tap(find.text('Mulai pakai Healthify'));
    await tester.pumpAndSettle();

    expect(find.text('Halo, Sari!'), findsOneWidget);
    expect(prefs.onboardingDone, isTrue);
  });

  testWidgets('tombol kembali Android di onboarding mundur satu langkah', (
    tester,
  ) async {
    final prefs = await _loggedInPrefs(onboardingDone: false);
    await _pumpApp(
      tester,
      prefs: prefs,
      repo: FakeAuthRepository(me: _halfwayUser),
    );

    await tester.tap(find.text('Perempuan'));
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Contoh: 165'),
      '158',
    );
    await tester.tap(find.text('Lanjut'));
    await tester.pumpAndSettle();
    expect(find.text('Langkah 2 dari 3'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.text('Langkah 1 dari 3'), findsOneWidget);
    // Isian sebelumnya tidak hilang.
    expect(find.text('158'), findsOneWidget);
  });

  testWidgets('ganti tema di Profil tersimpan ke SharedPreferences', (
    tester,
  ) async {
    final prefs = await _loggedInPrefs();
    await _pumpApp(tester, prefs: prefs, repo: FakeAuthRepository());

    await tester.tap(find.text('Profil'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gelap'));
    await tester.pumpAndSettle();

    expect(prefs.themeMode, ThemeMode.dark);
    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.themeMode, ThemeMode.dark);
  });

  testWidgets('logout dari Profil → Login, data user terhapus, tema tetap', (
    tester,
  ) async {
    final prefs = await _loggedInPrefs();
    await prefs.saveThemeMode(ThemeMode.dark);
    final repo = FakeAuthRepository();
    await _pumpApp(tester, prefs: prefs, repo: repo);

    await tester.tap(find.text('Profil'));
    await tester.pumpAndSettle();
    // Gulir sampai "Keluar" tidak tertutup tab bar yang melayang.
    await tester.scrollUntilVisible(
      find.text('Keluar').hitTestable(),
      200,
      scrollable: find.byType(Scrollable).hitTestable().first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Keluar'));
    await tester.pumpAndSettle();
    expect(find.text('Keluar dari Healthify?'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Keluar'));
    await tester.pumpAndSettle();

    expect(repo.signOutCalls, 1);
    expect(find.text('Masuk dengan Google'), findsOneWidget);
    expect(prefs.storedKeys, {PrefKeys.themeMode});
    expect(prefs.themeMode, ThemeMode.dark);
  });

  testWidgets('tombol kembali Android di tab lain → kembali ke Beranda', (
    tester,
  ) async {
    await _pumpApp(
      tester,
      prefs: await _loggedInPrefs(),
      repo: FakeAuthRepository(),
    );

    await tester.tap(find.text('Obat'));
    await tester.pumpAndSettle();
    expect(find.text('Belum ada obat'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.text('Halo, Sari!'), findsOneWidget);
  });

  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('aksesibilitas Login & Onboarding (tema ${mode.name})', (
      tester,
    ) async {
      final prefs = await createTestPrefs();
      await prefs.saveThemeMode(mode);
      await _pumpApp(
        tester,
        prefs: prefs,
        repo: FakeAuthRepository(me: _halfwayUser),
      );

      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));

      await tester.tap(find.text('Masuk dengan Google'));
      await tester.pumpAndSettle();
      expect(find.text('Langkah 1 dari 3'), findsOneWidget);

      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
    });
  }
}
