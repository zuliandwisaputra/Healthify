import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healthify/core/prefs_service.dart';
import 'package:healthify/models/daily_goals.dart';

import '../helpers/fakes.dart';

void main() {
  test('kosong: belum login, tema sistem, target default PRD', () async {
    final prefs = await createTestPrefs();

    expect(prefs.authToken, isNull);
    expect(prefs.userProfile, isNull);
    expect(prefs.onboardingDone, isFalse);
    expect(prefs.themeMode, ThemeMode.system);
    expect(prefs.dailyGoals, const DailyGoals());
    expect(prefs.dailyGoals.steps, 8000);
    expect(prefs.dailyGoals.waterMl, 2000);
  });

  test('simpan lalu ambil semua nilai', () async {
    final prefs = await createTestPrefs();

    await prefs.saveAuthToken('1|abc');
    await prefs.saveUserProfile(testUser(heightCm: 158, initialWeightKg: 62.5));
    await prefs.setOnboardingDone(true);
    await prefs.saveThemeMode(ThemeMode.dark);
    await prefs.saveDailyGoals(const DailyGoals(steps: 10000));

    expect(prefs.authToken, '1|abc');
    expect(prefs.userProfile?.name, 'Sari Wulandari');
    expect(prefs.userProfile?.heightCm, 158);
    expect(prefs.userProfile?.initialWeightKg, 62.5);
    expect(prefs.onboardingDone, isTrue);
    expect(prefs.themeMode, ThemeMode.dark);
    expect(prefs.dailyGoals.steps, 10000);
  });

  test('nilai bertahan setelah aplikasi dibuka ulang', () async {
    final first = await createTestPrefs();
    await first.saveAuthToken('1|abc');
    await first.saveThemeMode(ThemeMode.light);

    // Instance baru membaca dari penyimpanan yang sama.
    final reopened = await PrefsService.create();

    expect(reopened.authToken, '1|abc');
    expect(reopened.themeMode, ThemeMode.light);
  });

  test('logout menghapus semua key milik user tetapi tema tetap', () async {
    final prefs = await createTestPrefs();
    await prefs.saveAuthToken('1|abc');
    await prefs.saveUserProfile(testUser());
    await prefs.setOnboardingDone(true);
    await prefs.saveDailyGoals(const DailyGoals(steps: 12000));
    await prefs.saveThemeMode(ThemeMode.dark);

    await prefs.clearUserData();

    expect(prefs.storedKeys, {PrefKeys.themeMode});
    expect(prefs.authToken, isNull);
    expect(prefs.userProfile, isNull);
    expect(prefs.onboardingDone, isFalse);
    expect(prefs.dailyGoals, const DailyGoals());
    expect(prefs.themeMode, ThemeMode.dark);
  });

  test('reset pengaturan menghapus tema', () async {
    final prefs = await createTestPrefs();
    await prefs.saveThemeMode(ThemeMode.dark);

    await prefs.resetSettings();

    expect(prefs.themeMode, ThemeMode.system);
    expect(prefs.storedKeys, isEmpty);
  });

  test('data rusak tidak membuat aplikasi crash', () async {
    final prefs = await createTestPrefs({
      PrefKeys.userProfile: '{bukan json',
      PrefKeys.dailyGoals: '[]',
    });

    expect(prefs.userProfile, isNull);
    expect(prefs.dailyGoals, const DailyGoals());
  });

  test('allowList berisi tepat 8 key dari PRD bagian 6', () {
    expect(PrefKeys.all, {
      'auth_token',
      'user_profile',
      'onboarding_done',
      'theme_mode',
      'daily_goals',
      'fasting_mode',
      'emergency_card_cache',
      'last_step_sync',
    });
    expect(PrefKeys.userScoped, isNot(contains(PrefKeys.themeMode)));
    expect(PrefKeys.userScoped, hasLength(7));
  });
}
