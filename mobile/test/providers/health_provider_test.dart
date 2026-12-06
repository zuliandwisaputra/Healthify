import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healthify/core/prefs_service.dart';
import 'package:healthify/models/daily_goals.dart';
import 'package:healthify/models/daily_log.dart';
import 'package:healthify/models/medication.dart';
import 'package:healthify/providers/auth_provider.dart';
import 'package:healthify/providers/health_provider.dart';
import 'package:healthify/providers/medication_provider.dart';
import 'package:healthify/providers/settings_provider.dart';
import 'package:healthify/repositories/auth_repo.dart';

import '../helpers/fakes.dart';

/// Kamis, 3 Desember 2026 pukul 10.00.
final _now = DateTime(2026, 12, 3, 10);

Future<void> _settle() async {
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

class _Harness {
  _Harness._(
    this.prefs,
    this.repo,
    this.sensor,
    this.auth,
    this.settings,
    this.meds,
    this.medRepo,
    this.health,
  );

  static Future<_Harness> create({
    double? initialWeightKg,
    List<MedicationDose> doses = const [],
  }) async {
    final prefs = await createTestPrefs();
    final authRepo = FakeAuthRepository(
      session: AuthSession(
        token: 't',
        user: testUser(
          profileCompleted: true,
          initialWeightKg: initialWeightKg,
        ),
        isNewUser: false,
      ),
    )..me = testUser(profileCompleted: true);
    final auth = AuthProvider(
      repository: authRepo,
      prefs: prefs,
      splashMinDuration: Duration.zero,
    );
    final settings = SettingsProvider(prefs);
    final medRepo = FakeMedicationRepository()..doses = [...doses];
    final meds = MedicationProvider(repository: medRepo, clock: () => _now);
    final repo = FakeHealthRepository();
    final sensor = FakeStepCounter();
    final health = HealthProvider(
      repository: repo,
      prefs: prefs,
      stepCounter: sensor,
      scoreSaveDelay: Duration.zero,
      clock: () => _now,
    );
    return _Harness._(
      prefs,
      repo,
      sensor,
      auth,
      settings,
      meds,
      medRepo,
      health,
    );
  }

  final PrefsService prefs;
  final FakeHealthRepository repo;
  final FakeStepCounter sensor;
  final AuthProvider auth;
  final SettingsProvider settings;
  final MedicationProvider meds;
  final FakeMedicationRepository medRepo;
  final HealthProvider health;

  /// Simulasikan ProxyProvider: login lalu teruskan dependensi.
  Future<void> login() async {
    await auth.signInWithGoogle();
    meds.updateAuth(auth);
    await _settle();
    sync();
    await _settle();
  }

  void sync() => health.updateDependencies(
    auth: auth,
    settings: settings,
    medications: meds,
  );
}

void main() {
  test('login → memuat catatan hari ini dan menyimpan Skor Sehat', () async {
    final h = await _Harness.create();
    h.repo.logs['2026-12-03'] = DailyLog(
      id: 1,
      date: DateTime(2026, 12, 3),
      steps: 4000,
      waterMl: 1000,
      sleepMinutes: 480,
      mood: 5,
    );

    await h.login();

    expect(h.health.todayLog?.steps, 4000);
    expect(h.health.todayScore.total, 72); // sama dengan kasus uji rumus
    expect(h.repo.savedFields.last, {'health_score': 72});
    expect(h.health.todayLog?.healthScore, 72);
  });

  test('tambah & hapus air memperbarui total dan skor', () async {
    final h = await _Harness.create();
    await h.login();

    expect(await h.health.addWater(250), isTrue);
    expect(await h.health.addWater(500), isTrue);
    expect(h.health.todayLog?.waterMl, 750);
    expect(h.health.selectedLog?.waterEntries, hasLength(2));

    final wrong = h.health.selectedLog!.waterEntries.last;
    expect(await h.health.deleteWater(wrong), isTrue);

    expect(h.health.todayLog?.waterMl, 250);
    expect(h.health.selectedLog?.waterEntries, hasLength(1));
    expect(h.health.todayScore.water, 20 * 250 / 2000);
  });

  test('tidur dari jam tidur & bangun (melewati tengah malam)', () async {
    final h = await _Harness.create();
    await h.login();

    await h.health.saveSleep(
      const TimeOfDay(hour: 22, minute: 30),
      const TimeOfDay(hour: 5, minute: 15),
    );

    expect(h.health.todayLog?.sleepMinutes, 405);
    expect(h.health.todayLog?.bedTime, '22:30');
  });

  test(
    'sensor: bacaan pertama jadi titik awal, selisih dikirim ke server',
    () async {
      final h = await _Harness.create();
      h.repo.logs['2026-12-03'] = DailyLog(
        id: 1,
        date: DateTime(2026, 12, 3),
        steps: 1000,
      );
      await h.login();

      h.sensor.emit(52000); // total sejak HP menyala → titik awal
      h.sensor.emit(52150);
      h.sensor.emit(52300);
      await _settle();

      expect(h.health.sensorStatus, SensorStatus.active);
      expect(h.health.pendingSteps, 300);
      expect(h.health.todayLog?.steps, 1300);

      await h.health.flushSteps();

      expect(h.repo.stepSyncs.single.delta, 300);
      expect(h.health.pendingSteps, 0);
      expect(h.health.todayLog?.steps, 1300);
      expect(h.prefs.lastStepSync, _now);
    },
  );

  test('sensor: HP dinyalakan ulang (angka turun) tidak dihitung', () async {
    final h = await _Harness.create();
    await h.login();

    h.sensor
      ..emit(5000)
      ..emit(5100)
      ..emit(20) // reboot
      ..emit(70);
    await _settle();

    expect(h.health.pendingSteps, 150);
  });

  test('sensor tidak tersedia (emulator) → status unavailable', () async {
    final h = await _Harness.create();
    await h.login();

    h.sensor.controller.addError(Exception('no sensor'));
    await _settle();

    expect(h.health.sensorStatus, SensorStatus.unavailable);
  });

  test('obat ditandai → Skor Sehat dihitung ulang', () async {
    final h = await _Harness.create(
      doses: [testDose(id: 1), testDose(id: 2, hour: 19)],
    );
    await h.login();
    expect(h.health.todayScore.medication, 0);

    await h.meds.markDose(h.meds.todayDoses.first, DoseStatus.taken);
    h.sync();

    expect(h.health.todayScore.medication, 10);
  });

  test('target harian dari pengaturan dipakai untuk skor', () async {
    final h = await _Harness.create();
    h.repo.logs['2026-12-03'] = DailyLog(
      id: 1,
      date: DateTime(2026, 12, 3),
      steps: 5000,
    );
    await h.login();
    expect(h.health.todayScore.steps, closeTo(25 * 5000 / 8000, 0.001));

    await h.settings.setDailyGoals(const DailyGoals(steps: 5000));
    h.sync();

    expect(h.health.todayScore.steps, 25);
  });

  test(
    'berat badan onboarding dikirim sekali lalu dihapus dari cache',
    () async {
      final h = await _Harness.create(initialWeightKg: 62.5);

      await h.login();

      expect(h.health.todayLog?.weightKg, 62.5);
      expect(h.auth.user?.initialWeightKg, isNull);
      expect(h.prefs.userProfile?.initialWeightKg, isNull);
    },
  );

  test('pilih tanggal lampau, tolak tanggal masa depan', () async {
    final h = await _Harness.create();
    h.repo.logs['2026-12-01'] = DailyLog(
      id: 9,
      date: DateTime(2026, 12, 1),
      mood: 2,
    );
    await h.login();

    await h.health.selectDate(DateTime(2026, 12, 1));
    expect(h.health.isTodaySelected, isFalse);
    expect(h.health.selectedLog?.mood, 2);

    await h.health.selectDate(DateTime(2026, 12, 5));
    expect(h.health.selectedDate, DateTime(2026, 12, 1));
  });

  test('hapus catatan hari ini', () async {
    final h = await _Harness.create();
    h.repo.logs['2026-12-03'] = DailyLog(
      id: 1,
      date: DateTime(2026, 12, 3),
      steps: 3000,
    );
    await h.login();

    expect(await h.health.deleteLog(DateTime(2026, 12, 3)), isTrue);

    expect(h.health.todayLog?.steps, 0);
    expect(h.health.todayLog?.isSaved, isFalse);
  });

  test('gagal memuat → state error dengan pesan', () async {
    final h = await _Harness.create();
    h.repo.error = offlineError;

    await h.login();

    expect(h.health.errorMessage, 'Tidak bisa terhubung ke server.');
    expect(h.health.todayLog, isNull);
  });

  test('logout → data dibersihkan', () async {
    final h = await _Harness.create();
    await h.login();
    await h.health.addWater(250);

    await h.auth.logout();
    h.sync();
    await _settle();

    expect(h.health.todayLog, isNull);
    expect(h.health.pendingSteps, 0);
  });

  group('grafik 7 hari', () {
    test('login memuat riwayat; hari kosong bernilai null', () async {
      final h = await _Harness.create();
      // Senin 30 Nov: skor 70; Rabu 2 Des: ada catatan tanpa skor.
      h.repo.logs['2026-11-30'] = DailyLog(
        id: 2,
        date: DateTime(2026, 11, 30),
        steps: 9000,
        healthScore: 70,
      );
      h.repo.logs['2026-12-02'] = DailyLog(
        id: 3,
        date: DateTime(2026, 12, 2),
        steps: 3000,
      );

      await h.login();
      final days = h.health.lastSevenDays;

      expect(days, hasLength(7));
      expect(days.first.date, DateTime(2026, 11, 27));
      expect(days.last.date, DateTime(2026, 12, 3));
      expect(days[3].score, 70);
      expect(days[3].steps, 9000);
      expect(days[5].score, isNull, reason: 'skor belum pernah disimpan');
      expect(days[5].steps, 3000);
      expect(days[0].steps, isNull);
      // Hari ini belum dicatat → kosong, bukan 0.
      expect(days.last.score, isNull);
      expect(days.last.steps, isNull);
    });

    test('hari ini memakai catatan & skor terbaru', () async {
      final h = await _Harness.create();
      h.repo.logs['2026-12-03'] = DailyLog(
        id: 1,
        date: DateTime(2026, 12, 3),
        mood: 4,
      );
      await h.login();

      await h.health.addWater(1000);
      await h.health.setSteps(4000);
      await _settle();
      final today = h.health.lastSevenDays.last;

      expect(today.steps, 4000);
      expect(today.score, h.health.todayScore.total);
      expect(today.score, greaterThan(0));
      // Skor yang tersimpan ikut memperbarui baris "Hari ini" di Riwayat.
      final row = h.health.history.firstWhere(
        (l) => l.date == DateTime(2026, 12, 3),
      );
      expect(row.healthScore, today.score);
    });
  });
}
