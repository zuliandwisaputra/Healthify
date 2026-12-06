import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:healthify/app/router.dart';
import 'package:healthify/app/theme.dart';
import 'package:healthify/core/date_utils.dart';
import 'package:healthify/core/prefs_service.dart';
import 'package:healthify/main.dart';
import 'package:healthify/models/daily_log.dart';
import 'package:healthify/models/fasting_mode.dart';
import 'package:healthify/models/server_status.dart';
import 'package:healthify/repositories/system_repo.dart';
import 'package:healthify/screens/shell/home_shell.dart';
import 'package:healthify/widgets/week_chart.dart';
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

typedef _App = ({PrefsService prefs, FakeSettingsRepository settings});

DateTime _daysAgo(int days) =>
    dateOnly(DateTime.now()).subtract(Duration(days: days));

/// Aplikasi lengkap, sudah login & onboarding selesai.
Future<_App> _pumpApp(
  WidgetTester tester, {
  FastingMode? fasting,
  FakeSettingsRepository? settings,
  List<DailyLog> logs = const [],
  ThemeMode theme = ThemeMode.light,
}) async {
  usePhoneScreen(tester);
  final prefs = await createTestPrefs();
  await prefs.saveAuthToken('1|token');
  await prefs.saveUserProfile(testUser(profileCompleted: true));
  await prefs.setOnboardingDone(true);
  await prefs.saveThemeMode(theme);
  if (fasting != null) await prefs.saveFastingMode(fasting);

  final health = FakeHealthRepository();
  for (final log in logs) {
    health.logs[apiDate(log.date)] = log;
  }
  final settingsRepo = settings ?? FakeSettingsRepository();

  await tester.pumpWidget(
    HealthifyApp(
      prefs: prefs,
      authRepository: FakeAuthRepository(me: testUser(profileCompleted: true)),
      systemRepository: _FakeSystemRepository(),
      healthRepository: health,
      settingsRepository: settingsRepo,
      medicationRepository: FakeMedicationRepository(),
      emergencyRepository: FakeEmergencyRepository(),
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
  return (prefs: prefs, settings: settingsRepo);
}

Finder get _visibleList => find.byType(Scrollable).hitTestable().first;

Future<void> _scrollTo(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder.hitTestable(),
    200,
    scrollable: _visibleList,
  );
  await tester.pumpAndSettle();
}

Future<void> _openTab(WidgetTester tester, String label) async {
  await tester.tap(
    find.descendant(of: find.byType(AppTabBar), matching: find.text(label)),
  );
  await tester.pumpAndSettle();
}

Future<void> _openFasting(WidgetTester tester) async {
  final context = tester.element(find.byType(Scaffold).first);
  GoRouter.of(context).goNamed(AppRoutes.fastingName);
  await tester.pumpAndSettle();
}

/// Kartu grafik saja (tanpa aplikasi penuh).
Future<void> _pumpChart(
  WidgetTester tester,
  List<DayStat> days, {
  bool reduceMotion = false,
}) async {
  usePhoneScreen(tester);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: MediaQuery(
        data: MediaQueryData(
          size: const Size(400, 860),
          disableAnimations: reduceMotion,
        ),
        child: Scaffold(
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [WeekChartCard(days: days, stepGoal: 8000)],
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

List<DayStat> _week(Map<int, (int?, int?)> values) => [
  for (var i = 6; i >= 0; i--)
    DayStat(date: _daysAgo(i), score: values[i]?.$1, steps: values[i]?.$2),
];

void main() {
  setUpAll(() => initializeDateFormatting('id'));

  group('Mode Puasa', () {
    testWidgets('aktifkan dari Profil → tersimpan di HP & server', (
      tester,
    ) async {
      final app = await _pumpApp(tester);
      await _openTab(tester, 'Profil');
      await _scrollTo(tester, find.text('Nonaktif'));

      await tester.tap(find.text('Mode Puasa'));
      await tester.pumpAndSettle();

      // Target air 2.000 ml dibagi ke 6 pengingat (18.00 … 04.00).
      expect(find.text('±350 ml tiap 2 jam'), findsOneWidget);
      for (final slot in ['20.00', '22.00', '00.00', '02.00', '04.00']) {
        expect(find.text(slot), findsOneWidget);
      }
      expect(
        find.bySemanticsLabel('Jam Berbuka: 18.00. Ketuk untuk mengubah.'),
        findsOneWidget,
      );

      await tester.tap(find.byType(SwitchListTile));
      await tester.pumpAndSettle();
      expect(find.textContaining('Aktifkan Mode Puasa agar'), findsNothing);
      await _scrollTo(tester, find.widgetWithText(FilledButton, 'Simpan'));
      await tester.tap(find.widgetWithText(FilledButton, 'Simpan'));
      await tester.pumpAndSettle();

      // SharedPreferences (SIMPAN) + CRUD Update ke server.
      expect(app.prefs.fastingMode.enabled, isTrue);
      expect(
        app.settings.savedFasting.single,
        const FastingMode(enabled: true),
      );
      expect(
        find.text('Mode Puasa aktif. Pengingat minum ikut jam berbuka–sahur.'),
        findsOneWidget,
      );
      // Kembali ke Profil dengan status terbaru.
      expect(find.text('Aktif · berbuka 18.00, sahur 04.30'), findsOneWidget);
    });

    testWidgets('offline → tetap tersimpan di HP', (tester) async {
      final settings = FakeSettingsRepository()..error = offlineError;
      final app = await _pumpApp(tester, settings: settings);
      await _openTab(tester, 'Profil');
      await _openFasting(tester);

      await tester.tap(find.byType(SwitchListTile));
      await tester.pumpAndSettle();
      await _scrollTo(tester, find.widgetWithText(FilledButton, 'Simpan'));
      await tester.tap(find.widgetWithText(FilledButton, 'Simpan'));
      await tester.pumpAndSettle();

      expect(app.prefs.fastingMode.enabled, isTrue);
      expect(settings.savedFasting, isEmpty);
      expect(
        find.text('Disimpan di HP. Akan disinkron saat online.'),
        findsOneWidget,
      );
    });

    testWidgets('Beranda & Catat menampilkan jadwal minum saat puasa', (
      tester,
    ) async {
      final app = await _pumpApp(
        tester,
        fasting: const FastingMode(enabled: true),
      );
      // Login: nilai lokal dikirim ke server (server masih default).
      expect(app.settings.savedFasting.single.enabled, isTrue);

      expect(
        find.byTooltip('Mode Puasa aktif: minum 18.00–04.30'),
        findsOneWidget,
      );
      await _openTab(tester, 'Catat');
      await _scrollTo(
        tester,
        find.text('Mode Puasa: minum 18.00–04.30, ±350 ml tiap 2 jam'),
      );
      expect(
        find.text('Mode Puasa: minum 18.00–04.30, ±350 ml tiap 2 jam'),
        findsOneWidget,
      );
    });

    for (final theme in [ThemeMode.light, ThemeMode.dark]) {
      testWidgets('layar Mode Puasa aksesibel (${theme.name})', (tester) async {
        await _pumpApp(tester, theme: theme);
        await _openTab(tester, 'Profil');
        await _openFasting(tester);
        await tester.tap(find.byType(SwitchListTile));
        await tester.pumpAndSettle();

        final handle = tester.ensureSemantics();
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        handle.dispose();
      });
    }

    testWidgets('teks 130% tanpa overflow (Mode Puasa & grafik)', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await _pumpApp(
        tester,
        logs: [
          DailyLog(id: 2, date: _daysAgo(1), steps: 9000, healthScore: 80),
        ],
      );
      await _scrollTo(tester, find.byType(WeekChartCard));
      await tester.tap(find.text('Langkah').last);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await _openTab(tester, 'Profil');
      await _openFasting(tester);
      await tester.tap(find.byType(SwitchListTile));
      await tester.pumpAndSettle();
      await _scrollTo(tester, find.widgetWithText(FilledButton, 'Simpan'));
      expect(tester.takeException(), isNull);
    });
  });

  group('Grafik 7 hari', () {
    testWidgets('Beranda: rata-rata skor & langkah + ringkasan TalkBack', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _pumpApp(
        tester,
        logs: [
          DailyLog(id: 2, date: _daysAgo(1), steps: 9000, healthScore: 80),
          DailyLog(id: 3, date: _daysAgo(3), steps: 5000, healthScore: 60),
        ],
      );
      await _scrollTo(tester, find.byType(WeekChartCard));

      expect(find.text('7 hari terakhir'), findsOneWidget);
      expect(find.text('70'), findsOneWidget);
      expect(find.text('2 dari 7 hari tercatat'), findsOneWidget);
      expect(
        find.bySemanticsLabel(
          RegExp(
            r'^Grafik Skor Sehat 7 hari terakhir\..*: skor 80\. '
            r'Hari ini: belum dicatat\.$',
          ),
        ),
        findsOneWidget,
      );

      await tester.tap(find.text('Langkah').last);
      await tester.pumpAndSettle();

      expect(find.text('7.000'), findsOneWidget);
      expect(find.text('1 dari 7 hari capai target 8.000'), findsOneWidget);
      expect(find.text('Target'), findsOneWidget);
      expect(
        find.bySemanticsLabel(
          RegExp(r'9\.000 langkah\. .*Target 8\.000 langkah\.$'),
        ),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('Riwayat memakai grafik yang sama', (tester) async {
      await _pumpApp(
        tester,
        logs: [
          DailyLog(id: 2, date: _daysAgo(1), steps: 9000, healthScore: 80),
        ],
      );
      final context = tester.element(find.byType(Scaffold).first);
      GoRouter.of(context).pushNamed(AppRoutes.historyName);
      await tester.pumpAndSettle();

      expect(find.text('Riwayat catatan'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(ListView).hitTestable().first,
          matching: find.byType(WeekChartCard),
        ),
        findsOneWidget,
      );
      expect(find.text('Kemarin'), findsOneWidget);
    });

    testWidgets('tanpa catatan → pesan kosong & batang tunggul', (
      tester,
    ) async {
      await _pumpChart(tester, _week(const {}));

      expect(find.text('–'), findsOneWidget);
      expect(find.text('Belum ada catatan dalam 7 hari ini.'), findsOneWidget);
      final chart = tester.widget<BarChart>(find.byType(BarChart));
      expect(
        chart.data.barGroups.map((g) => g.barRods.single.toY),
        everyElement(lessThan(5)),
      );
    });

    testWidgets('ketuk hari → tooltip menetap, ketuk lagi → tutup', (
      tester,
    ) async {
      await _pumpChart(tester, _week({0: (72, 6000), 1: (80, 9000)}));
      List<int> tooltipOf(int i) => tester
          .widget<BarChart>(find.byType(BarChart))
          .data
          .barGroups[i]
          .showingTooltipIndicators;

      final rect = tester.getRect(find.byType(BarChart));
      final slot = (rect.width - 36) / 7;
      // Kolom hari ini (paling kanan), di atas batangnya pun bisa diketuk.
      final today = Offset(rect.right - slot / 2, rect.top + 12);
      await tester.tapAt(today);
      await tester.pumpAndSettle();
      expect(tooltipOf(6), [0]);
      expect(tooltipOf(5), isEmpty);

      await tester.tapAt(today);
      await tester.pumpAndSettle();
      expect(tooltipOf(6), isEmpty);
    });

    testWidgets('riwayat gagal dimuat → petunjuk tarik untuk segarkan', (
      tester,
    ) async {
      usePhoneScreen(tester);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: WeekChartCard(
              days: _week({0: (72, 6000)}),
              stepGoal: 8000,
              historyFailed: true,
            ),
          ),
        ),
      );
      expect(
        find.text('Riwayat belum termuat. Tarik ke bawah untuk mencoba lagi.'),
        findsOneWidget,
      );
    });

    testWidgets('kurangi animasi → grafik tanpa animasi', (tester) async {
      await _pumpChart(tester, _week({0: (72, 6000)}), reduceMotion: true);
      expect(
        tester.widget<BarChart>(find.byType(BarChart)).duration,
        Duration.zero,
      );

      await _pumpChart(tester, _week({0: (72, 6000)}));
      expect(
        tester.widget<BarChart>(find.byType(BarChart)).duration,
        const Duration(milliseconds: 300),
      );
    });
  });
}
