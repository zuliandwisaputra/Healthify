import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healthify/core/prefs_service.dart';
import 'package:healthify/main.dart';
import 'package:healthify/models/daily_log.dart';
import 'package:healthify/models/emergency_card.dart';
import 'package:healthify/models/medication.dart';
import 'package:healthify/models/server_status.dart';
import 'package:healthify/repositories/system_repo.dart';
import 'package:healthify/screens/shell/home_shell.dart';
import 'package:healthify/widgets/surface.dart';
import 'package:intl/date_symbol_data_local.dart';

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

class _App {
  _App(this.prefs, this.health, this.meds, this.emergency);

  final PrefsService prefs;
  final FakeHealthRepository health;
  final FakeMedicationRepository meds;
  final FakeEmergencyRepository emergency;
}

String _today() {
  final now = DateTime.now();
  return '${now.year.toString().padLeft(4, '0')}-'
      '${now.month.toString().padLeft(2, '0')}-'
      '${now.day.toString().padLeft(2, '0')}';
}

/// Jalankan aplikasi lengkap dalam keadaan sudah login & onboarding selesai.
Future<_App> _pumpLoggedIn(
  WidgetTester tester, {
  DailyLog? todayLog,
  List<MedicationDose> doses = const [],
  List<Medication> medications = const [],
  EmergencyCard? card,
  ThemeMode theme = ThemeMode.light,
}) async {
  usePhoneScreen(tester);
  final prefs = await createTestPrefs();
  await prefs.saveAuthToken('1|token');
  await prefs.saveUserProfile(
    testUser(
      profileCompleted: true,
      birthDate: DateTime(1972, 8, 17),
      heightCm: 158,
    ),
  );
  await prefs.setOnboardingDone(true);
  await prefs.saveThemeMode(theme);

  final health = FakeHealthRepository();
  if (todayLog != null) health.logs[_today()] = todayLog;
  final meds = FakeMedicationRepository()
    ..doses = [...doses]
    ..medications = [...medications];
  final emergency = FakeEmergencyRepository()..card = card;

  await tester.pumpWidget(
    HealthifyApp(
      prefs: prefs,
      authRepository: FakeAuthRepository(me: testUser(profileCompleted: true)),
      systemRepository: _FakeSystemRepository(),
      healthRepository: health,
      settingsRepository: FakeSettingsRepository(),
      medicationRepository: meds,
      emergencyRepository: emergency,
      circleRepository: FakeCircleRepository(),
      challengeRepository: FakeChallengeRepository(),
      permissionService: FakePermissionService(),
      stepCounter: FakeStepCounter(),
      notificationRepository: FakeNotificationRepository(),
      pushService: FakePushService(),
      splashMinDuration: Duration.zero,
    ),
  );
  await tester.pumpAndSettle();
  return _App(prefs, health, meds, emergency);
}

/// Scroll daftar yang sedang tampil sampai [finder] benar-benar bisa disentuh
/// (tidak tertutup bottom navigation). Tab lain tetap hidup di latar oleh
/// StatefulShellRoute, jadi Scrollable dipilih yang terlihat saja.
Future<void> _scrollTo(
  WidgetTester tester,
  Finder finder, {
  double delta = 200,
}) async {
  await tester.scrollUntilVisible(
    finder.hitTestable(),
    delta,
    scrollable: find.byType(Scrollable).hitTestable().first,
  );
  await tester.pumpAndSettle();
}

/// Buka tab di bottom navigation (teks yang sama bisa muncul di halaman).
Future<void> _openTab(WidgetTester tester, String label) async {
  await tester.tap(
    find.descendant(of: find.byType(AppTabBar), matching: find.text(label)),
  );
  await tester.pumpAndSettle();
}

DailyLog _sampleLog() => DailyLog(
  id: 1,
  date: DateTime.now(),
  steps: 4000,
  waterMl: 1000,
  sleepMinutes: 480,
  mood: 5,
);

void main() {
  setUpAll(() => initializeDateFormatting('id'));

  group('Beranda', () {
    testWidgets('menampilkan Skor Sehat, metrik, dan obat berikutnya', (
      tester,
    ) async {
      await _pumpLoggedIn(
        tester,
        todayLog: _sampleLog(),
        doses: [testDose(id: 1, hour: 23)],
      );

      expect(find.text('Skor Sehat hari ini'), findsOneWidget);
      // 12,5 + 10 + 20 + 15 + 0 (obat belum diminum) = 57,5 → 58
      // Ring Skor Sehat + rata-rata grafik 7 hari (hanya hari ini tercatat).
      expect(find.text('58'), findsNWidgets(2));
      expect(find.text('Cukup'), findsOneWidget);
      expect(find.text('4.000'), findsOneWidget);
      expect(find.text('dari 8.000'), findsOneWidget);
      await _scrollTo(tester, find.text('Amlodipine 5 mg'));
      expect(find.text('Amlodipine 5 mg'), findsOneWidget);

      await tester.tap(find.widgetWithText(FilledButton, 'Diminum'));
      await tester.pumpAndSettle();

      expect(find.text('Semua obat hari ini sudah ditandai.'), findsOneWidget);
      // Skor baru disimpan ke server (lalu tampil) setelah jeda 2 detik.
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      await _scrollTo(tester, find.text('Skor Sehat hari ini'), delta: -200);
      expect(
        find.descendant(of: find.byType(LeafHeader), matching: find.text('78')),
        findsOneWidget,
        reason: 'skor naik 20 poin',
      );
    });

    testWidgets('shortcut ke Kartu Darurat & Riwayat', (tester) async {
      await _pumpLoggedIn(tester, todayLog: _sampleLog());

      await _scrollTo(tester, find.text('Kartu Darurat'));
      await tester.tap(find.text('Kartu Darurat'));
      await tester.pumpAndSettle();
      expect(find.text('Belum ada Kartu Darurat'), findsOneWidget);
    });
  });

  group('Catat Harian', () {
    testWidgets('tambah air lalu hapus dengan Urungkan', (tester) async {
      final app = await _pumpLoggedIn(tester);
      await _openTab(tester, 'Catat');

      await tester.tap(find.text('+250 ml'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('+500 ml'));
      await tester.pumpAndSettle();
      expect(find.text('750 / 2.000 ml'), findsOneWidget);

      final delete500 = find.byWidgetPredicate(
        (w) => w is IconButton && (w.tooltip ?? '').startsWith('Hapus 500 ml'),
      );
      await _scrollTo(tester, delete500, delta: 100);
      await tester.tap(delete500);
      await tester.pumpAndSettle();
      expect(find.text('500 ml dihapus.'), findsOneWidget);
      expect(app.health.logs[_today()]?.waterMl, 250);

      await tester.tap(find.text('Urungkan'));
      await tester.pumpAndSettle();
      expect(app.health.logs[_today()]?.waterMl, 750);
    });

    testWidgets('isi langkah manual dengan validasi', (tester) async {
      final app = await _pumpLoggedIn(tester);
      await _openTab(tester, 'Catat');

      await tester.tap(find.text('Isi manual'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).last, '200000');
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();
      expect(find.text('Isi antara 0–100.000.'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField).last, '6500');
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();

      expect(app.health.logs[_today()]?.steps, 6500);
      expect(find.text('6.500 / 8.000'), findsOneWidget);
    });

    testWidgets('simpan mood & energi', (tester) async {
      final app = await _pumpLoggedIn(tester);
      await _openTab(tester, 'Catat');

      await _scrollTo(tester, find.text('Bagaimana perasaanmu?'));
      await tester.tap(find.byTooltip('Mood Baik'));
      await tester.pumpAndSettle();
      await _scrollTo(tester, find.text('Simpan mood'));
      await tester.tap(find.text('Simpan mood'));
      await tester.pumpAndSettle();

      expect(app.health.logs[_today()]?.mood, 4);
    });
  });

  group('Obat', () {
    testWidgets('form obat: validasi lalu tambah obat', (tester) async {
      final app = await _pumpLoggedIn(tester);
      await _openTab(tester, 'Obat');
      await tester.tap(find.text('Tambah obat pertama'));
      await tester.pumpAndSettle();

      await _scrollTo(tester, find.text('Simpan obat'));
      await tester.tap(find.text('Simpan obat'));
      await tester.pumpAndSettle();
      expect(find.text('Tambahkan minimal satu jam minum.'), findsOneWidget);
      await _scrollTo(tester, find.text('Nama obat wajib diisi.'), delta: -200);
      expect(find.text('Nama obat wajib diisi.'), findsOneWidget);
      expect(app.meds.lastInput, isNull);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Nama obat'),
        'Amlodipine',
      );
      await tester.tap(find.text('Tambah jam'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OKE'));
      await tester.pumpAndSettle();
      expect(find.text('07:00'), findsOneWidget);

      await _scrollTo(tester, find.text('Simpan obat'));
      await tester.tap(find.text('Simpan obat'));
      await tester.pumpAndSettle();

      expect(app.meds.lastInput?.name, 'Amlodipine');
      expect(app.meds.lastInput?.times, ['07:00']);
      expect(app.meds.lastInput?.daysOfWeek, hasLength(7));
      expect(find.text('Daftar obat'), findsOneWidget);
    });

    testWidgets('tandai dosis lewati', (tester) async {
      final app = await _pumpLoggedIn(
        tester,
        doses: [testDose(id: 1)],
        medications: [
          Medication(
            id: 10,
            name: 'Amlodipine',
            startDate: DateTime(2026, 12, 1),
            daysOfWeek: const [1, 2, 3, 4, 5, 6, 7],
            times: const ['07:00'],
          ),
        ],
      );
      await _openTab(tester, 'Obat');

      await tester.tap(find.text('Lewati'));
      await tester.pumpAndSettle();

      expect(app.meds.doses.single.status, DoseStatus.skipped);
      expect(find.text('Dilewati'), findsOneWidget);
    });
  });

  group('Kartu Darurat', () {
    testWidgets('buat kartu: validasi kontak lalu simpan', (tester) async {
      final app = await _pumpLoggedIn(tester);
      await _openTab(tester, 'Profil');
      await _scrollTo(tester, find.text('Kartu Darurat'));
      await tester.tap(find.text('Kartu Darurat'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Buat Kartu Darurat'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('O+'));
      await _scrollTo(tester, find.text('Simpan kartu'));
      await tester.tap(find.text('Simpan kartu'));
      await tester.pumpAndSettle();
      expect(find.text('Nama wajib diisi.'), findsOneWidget);
      expect(find.text('Nomor telepon tidak valid.'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Nama'),
        'Dinda',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Nomor telepon'),
        '081234567890',
      );
      await tester.tap(find.text('Simpan kartu'));
      await tester.pumpAndSettle();

      expect(app.emergency.card?.bloodType, 'O+');
      expect(app.emergency.card?.contacts.single.name, 'Dinda');
      expect(find.text('Dinda'), findsOneWidget);
      expect(find.text('Telepon'), findsOneWidget);
    });

    testWidgets('offline: kartu dari cache dengan penanda', (tester) async {
      final app = await _pumpLoggedIn(
        tester,
        card: const EmergencyCard(
          bloodType: 'B+',
          contacts: [EmergencyContact(name: 'Dinda', phone: '0812345678')],
        ),
      );
      app.emergency.offline = true;
      await _openTab(tester, 'Profil');
      await _scrollTo(tester, find.text('Kartu Darurat'));
      await tester.tap(find.text('Kartu Darurat'));
      await tester.pumpAndSettle();

      expect(find.text('B+'), findsOneWidget);
      expect(
        find.text('Sedang offline. Menampilkan salinan yang tersimpan di HP.'),
        findsOneWidget,
      );
      expect(find.byTooltip('Ubah kartu'), findsNothing);
    });
  });

  group('Aksesibilitas', () {
    for (final mode in [ThemeMode.light, ThemeMode.dark]) {
      testWidgets('Beranda, Catat, Obat (tema ${mode.name})', (tester) async {
        await _pumpLoggedIn(
          tester,
          todayLog: _sampleLog(),
          doses: [testDose(id: 1, hour: 23)],
          medications: [
            Medication(
              id: 10,
              name: 'Amlodipine',
              startDate: DateTime(2026, 12, 1),
              daysOfWeek: const [1, 2, 3, 4, 5, 6, 7],
              times: const ['23:00'],
            ),
          ],
          theme: mode,
        );

        for (final tab in ['Beranda', 'Catat', 'Obat']) {
          await _openTab(tester, tab);
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(textContrastGuideline));
        }
      });
    }

    testWidgets('font sistem 130% tanpa overflow', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await _pumpLoggedIn(tester, todayLog: _sampleLog());
      for (final tab in ['Catat', 'Obat', 'Profil', 'Beranda']) {
        await _openTab(tester, tab);
      }

      expect(tester.takeException(), isNull);
    });
  });
}
