import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healthify/models/daily_goals.dart';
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
}
