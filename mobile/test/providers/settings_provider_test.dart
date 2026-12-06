import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healthify/core/api_client.dart';
import 'package:healthify/models/daily_goals.dart';
import 'package:healthify/models/fasting_mode.dart';
import 'package:healthify/providers/auth_provider.dart';
import 'package:healthify/providers/settings_provider.dart';

import '../helpers/fakes.dart';

void main() {
  test('memuat tema & target dari SharedPreferences', () async {
    final prefs = await createTestPrefs();
    await prefs.saveThemeMode(ThemeMode.dark);
    await prefs.saveDailyGoals(const DailyGoals(waterMl: 2500));

    final settings = SettingsProvider(prefs);

    expect(settings.themeMode, ThemeMode.dark);
    expect(settings.dailyGoals.waterMl, 2500);
  });

  test('ubah tema: listener diberi tahu & nilai tersimpan', () async {
    final prefs = await createTestPrefs();
    final settings = SettingsProvider(prefs);
    var notified = 0;
    settings.addListener(() => notified++);

    await settings.setThemeMode(ThemeMode.light);
    await settings.setThemeMode(ThemeMode.light); // sama → tidak notify lagi

    expect(notified, 1);
    expect(prefs.themeMode, ThemeMode.light);
  });

  test('ubah target harian tersimpan sebagai JSON', () async {
    final prefs = await createTestPrefs();
    final settings = SettingsProvider(prefs);

    await settings.setDailyGoals(const DailyGoals(steps: 6000));

    expect(prefs.dailyGoals.steps, 6000);
    expect(settings.storedKeys, ['daily_goals']);
  });

  test('reset pengaturan kembali ke tema sistem', () async {
    final prefs = await createTestPrefs();
    final settings = SettingsProvider(prefs);
    await settings.setThemeMode(ThemeMode.dark);

    await settings.resetSettings();

    expect(settings.themeMode, ThemeMode.system);
  });

  test('ProxyProvider: setelah logout target kembali ke default', () async {
    final prefs = await createTestPrefs();
    final repo = FakeAuthRepository();
    final auth = AuthProvider(
      repository: repo,
      prefs: prefs,
      splashMinDuration: Duration.zero,
    );
    final settings = SettingsProvider(prefs);

    await auth.signInWithGoogle();
    settings.updateAuth(auth);
    await settings.setDailyGoals(const DailyGoals(steps: 12000));

    await auth.logout();
    settings.updateAuth(auth);
    await Future<void>.delayed(Duration.zero);

    expect(settings.dailyGoals, const DailyGoals());
  });

  group('Mode Puasa', () {
    const ramadan = FastingMode(
      enabled: true,
      sahur: TimeOfDay(hour: 4, minute: 15),
      iftar: TimeOfDay(hour: 17, minute: 55),
    );

    Future<(AuthProvider, SettingsProvider, FakeSettingsRepository)> login({
      FakeSettingsRepository? server,
      Future<void> Function(SettingsProvider)? beforeLogin,
    }) async {
      final prefs = await createTestPrefs();
      final repo = server ?? FakeSettingsRepository();
      final auth = AuthProvider(
        repository: FakeAuthRepository(),
        prefs: prefs,
        splashMinDuration: Duration.zero,
      );
      final settings = SettingsProvider(prefs, repository: repo);
      await beforeLogin?.call(settings);
      await auth.signInWithGoogle();
      settings.updateAuth(auth);
      await pumpEventQueue();
      return (auth, settings, repo);
    }

    test('aktifkan → tersimpan di HP & terkirim ke server', () async {
      final (_, settings, repo) = await login();
      var notified = 0;
      settings.addListener(() => notified++);

      final synced = await settings.setFastingMode(ramadan);

      expect(synced, isTrue);
      expect(settings.fastingMode, ramadan);
      expect(settings.storedKeys, contains('fasting_mode'));
      expect(repo.savedFasting, [ramadan]);
      expect(notified, 1);
    });

    test('server gagal → tetap tersimpan di HP, hasil false', () async {
      final (_, settings, repo) = await login();
      repo.error = const ApiException('Tidak ada koneksi internet.');

      final synced = await settings.setFastingMode(ramadan);

      expect(synced, isFalse);
      expect(settings.fastingMode, ramadan);
    });

    test('login di HP baru → Mode Puasa diambil dari server', () async {
      final (_, settings, _) = await login(
        server: FakeSettingsRepository()..serverFasting = ramadan,
      );

      expect(settings.fastingMode, ramadan);
      expect(settings.storedKeys, contains('fasting_mode'));
    });

    test(
      'diatur saat offline & server masih bawaan → dikirim saat sinkron',
      () async {
        final (_, settings, repo) = await login(
          beforeLogin: (settings) => settings.setFastingMode(ramadan),
        );

        expect(repo.savedFasting, [ramadan]);
        expect(settings.fastingMode, ramadan);
      },
    );

    test('logout → Mode Puasa kembali nonaktif', () async {
      final (auth, settings, _) = await login();
      await settings.setFastingMode(ramadan);

      await auth.logout();
      settings.updateAuth(auth);
      await pumpEventQueue();

      expect(settings.fastingMode, const FastingMode());
      expect(settings.storedKeys, isNot(contains('fasting_mode')));
    });
  });
}
