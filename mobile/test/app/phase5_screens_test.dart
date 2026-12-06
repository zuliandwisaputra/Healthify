import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healthify/core/realtime_service.dart';
import 'package:healthify/main.dart';
import 'package:healthify/models/challenge.dart';
import 'package:healthify/models/circle.dart';
import 'package:healthify/models/medication.dart';
import 'package:healthify/models/server_status.dart';
import 'package:healthify/providers/circle_provider.dart';
import 'package:healthify/repositories/system_repo.dart';
import 'package:healthify/screens/shell/home_shell.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

import '../helpers/fakes.dart';

/// WebSocket (Fase 5): layar realtime S7 Feed, S9 Leaderboard, S12 Pantau
/// Pendamping + toast colek. Event Reverb disimulasikan [FakeRealtimeService].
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

/// Aplikasi lengkap (sudah login); [tab] = tab yang dibuka setelah tampil.
Future<void> _pumpApp(
  WidgetTester tester, {
  required FakeRealtimeService realtime,
  required FakeCircleRepository circles,
  FakeChallengeRepository? challenges,
  ThemeMode theme = ThemeMode.light,
  String? tab = 'Circle',
}) async {
  usePhoneScreen(tester);
  final prefs = await createTestPrefs();
  await prefs.saveAuthToken('1|token');
  await prefs.saveUserProfile(testUser(profileCompleted: true));
  await prefs.setOnboardingDone(true);
  await prefs.saveThemeMode(theme);

  await tester.pumpWidget(
    HealthifyApp(
      prefs: prefs,
      authRepository: FakeAuthRepository(me: testUser(profileCompleted: true)),
      systemRepository: _FakeSystemRepository(),
      healthRepository: FakeHealthRepository(),
      settingsRepository: FakeSettingsRepository(),
      medicationRepository: FakeMedicationRepository(),
      emergencyRepository: FakeEmergencyRepository(),
      circleRepository: circles,
      challengeRepository: challenges ?? FakeChallengeRepository(),
      permissionService: FakePermissionService(),
      stepCounter: FakeStepCounter(),
      notificationRepository: FakeNotificationRepository(),
      pushService: FakePushService(),
      realtimeService: realtime,
      splashMinDuration: Duration.zero,
    ),
  );
  await tester.pumpAndSettle();
  if (tab != null) await _openTab(tester, tab);
}

Future<void> _openTab(WidgetTester tester, String label) async {
  await tester.tap(
    find.descendant(of: find.byType(AppTabBar), matching: find.text(label)),
  );
  await tester.pumpAndSettle();
}

/// Gulir daftar yang sedang tampil sampai [finder] bisa disentuh.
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

CircleProvider _circleProvider(WidgetTester tester) =>
    tester.element(find.byType(HomeShell)).read<CircleProvider>();

/// Circle "Keluarga Wulandari" (saya pemilik + Budi) dengan feed.
FakeCircleRepository _familyCircle() => FakeCircleRepository()
  ..circles[7] = testCircle()
  ..activities[7] = [testActivity(id: 2), testActivity(id: 1)];

/// Tantangan langkah: saya (5.000) di atas Budi (3.000).
FakeChallengeRepository _stepsChallenge() => FakeChallengeRepository()
  ..challenges[30] = testChallenge(joined: true, participantCount: 2)
  ..entries[30] = const [
    LeaderboardEntry(
      rank: 1,
      userId: 1,
      name: 'Sari Wulandari',
      totalProgress: 5000,
      daysMet: 0,
      isMe: true,
    ),
    LeaderboardEntry(
      rank: 2,
      userId: 2,
      name: 'Budi Santoso',
      totalProgress: 3000,
      daysMet: 0,
      isMe: false,
    ),
  ];

/// Saya mendampingi Budi (user 2): satu dosis diminum, satu belum.
FakeCircleRepository _caregiverCircle() => FakeCircleRepository()
  ..circles[7] = testCircle(
    caregivers: const [
      CaregiverLink(
        id: 5,
        caregiverId: 1,
        caregiverName: 'Sari Wulandari',
        patientId: 2,
        patientName: 'Budi Santoso',
      ),
    ],
  )
  ..patients[2] = PatientToday(
    patientId: 2,
    name: 'Budi Santoso',
    doses: [
      testDose(id: 1, hour: 7, status: DoseStatus.taken),
      testDose(id: 2, hour: 19, name: 'Metformin'),
    ],
  );

/// Isi event `LeaderboardUpdated`: Budi menyalip saya.
Map<String, dynamic> _budiOvertakes() => {
  'challenge_id': 30,
  'entries': [
    {
      'rank': 1,
      'user_id': 2,
      'name': 'Budi Santoso',
      'avatar_url': null,
      'total_progress': 6200,
      'days_met': 0,
      'is_me': false,
    },
    {
      'rank': 2,
      'user_id': 1,
      'name': 'Sari Wulandari',
      'avatar_url': null,
      'total_progress': 5000,
      'days_met': 0,
      'is_me': false,
    },
  ],
};

Future<void> _openChallenge(WidgetTester tester) async {
  await _scrollTo(tester, find.text('7 hari 8.000 langkah'));
  await tester.tap(find.text('7 hari 8.000 langkah'));
  await tester.pumpAndSettle();
}

Future<void> _openCaregiver(WidgetTester tester) async {
  await _scrollTo(tester, find.text('Kamu mendampingi'));
  await tester.tap(find.text('Lihat status obat hari ini'));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() => initializeDateFormatting('id'));

  group('Koneksi WebSocket', () {
    testWidgets('login → tersambung dengan token Sanctum & badge Live tampil', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final realtime = FakeRealtimeService();
      await _pumpApp(tester, realtime: realtime, circles: _familyCircle());

      expect(realtime.connected, ['1|token']);
      expect(realtime.channels, containsAll(['circle.7', 'caregiver.1']));
      await _scrollTo(tester, find.text('Aktivitas'));
      expect(find.text('Live'), findsOneWidget);
      expect(find.bySemanticsLabel('Pembaruan langsung aktif'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('koneksi putus → badge Live hilang, layar tetap jalan', (
      tester,
    ) async {
      final realtime = FakeRealtimeService();
      await _pumpApp(tester, realtime: realtime, circles: _familyCircle());
      await _scrollTo(tester, find.text('Aktivitas'));

      realtime.status = RealtimeStatus.offline;
      await tester.pumpAndSettle();

      expect(find.text('Live'), findsNothing);
      expect(
        find.text('Budi Santoso mencapai 8.000 langkah hari ini'),
        findsWidgets,
      );
    });

    testWidgets('logout → koneksi WebSocket ditutup', (tester) async {
      final realtime = FakeRealtimeService();
      await _pumpApp(
        tester,
        realtime: realtime,
        circles: _familyCircle(),
        tab: 'Profil',
      );

      await _scrollTo(tester, find.text('Keluar'));
      await tester.tap(find.text('Keluar'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Keluar'));
      await tester.pumpAndSettle();

      expect(realtime.disconnectCalls, greaterThan(0));
      expect(realtime.channels, isEmpty);
    });
  });

  group('Circle Feed (S7)', () {
    testWidgets('ActivityCreated → aktivitas baru muncul paling atas', (
      tester,
    ) async {
      final realtime = FakeRealtimeService();
      await _pumpApp(tester, realtime: realtime, circles: _familyCircle());
      await _scrollTo(tester, find.text('Aktivitas'));

      realtime.emit(
        'circle.7',
        'ActivityCreated',
        activityJson(
          id: 9,
          type: 'water_goal',
          message: 'Budi Santoso mencapai target minum 2.000 ml',
        ),
      );
      await tester.pump();
      // Sedang disorot (animasi berjalan), lalu selesai dengan tenang.
      expect(tester.hasRunningAnimations, isTrue);
      await tester.pumpAndSettle();

      final fresh = find.text('Budi Santoso mencapai target minum 2.000 ml');
      expect(fresh, findsOneWidget);
      final older = find.text('Budi Santoso mencapai 8.000 langkah hari ini');
      expect(
        tester.getTopLeft(fresh).dy,
        lessThan(tester.getTopLeft(older.first).dy),
      );
    });
  });

  group('Toast colek', () {
    testWidgets('NudgeSent untuk saya → toast di tab mana pun, "Lihat" '
        'membuka circle-nya', (tester) async {
      final realtime = FakeRealtimeService();
      final circles = _familyCircle()
        ..circles[8] = testCircle(id: 8, name: 'Geng Lari', iAmOwner: false);
      await _pumpApp(tester, realtime: realtime, circles: circles);
      // Pilih circle lain dulu, lalu pindah ke Beranda.
      await tester.ensureVisible(find.text('Geng Lari'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Geng Lari'));
      await tester.pumpAndSettle();
      expect(_circleProvider(tester).selectedCircle?.id, 8);
      await _openTab(tester, 'Beranda');

      realtime.emit('circle.7', 'NudgeSent', {
        'id': 1,
        'circle_id': 7,
        'circle_name': 'Keluarga Wulandari',
        'from': {'id': 2, 'name': 'Budi Santoso'},
        'to_user_id': 1,
        'message': 'Ayo jalan sore!',
      });
      await tester.pumpAndSettle();

      expect(
        find.text('Budi Santoso mencolekmu: "Ayo jalan sore!"'),
        findsOneWidget,
      );
      await tester.tap(find.text('Lihat'));
      await tester.pumpAndSettle();

      expect(_circleProvider(tester).selectedCircle?.id, 7);
      expect(find.text('Anggota hari ini'), findsOneWidget);
    });

    testWidgets('colek untuk anggota lain tidak memunculkan toast', (
      tester,
    ) async {
      final realtime = FakeRealtimeService();
      await _pumpApp(tester, realtime: realtime, circles: _familyCircle());

      realtime.emit('circle.7', 'NudgeSent', {
        'id': 1,
        'circle_id': 7,
        'circle_name': 'Keluarga Wulandari',
        'from': {'id': 1, 'name': 'Sari Wulandari'},
        'to_user_id': 2,
        'message': null,
      });
      await tester.pumpAndSettle();

      expect(find.byType(SnackBar), findsNothing);
    });
  });

  group('Leaderboard (S9)', () {
    testWidgets('LeaderboardUpdated → urutan berubah tanpa tarik-segarkan', (
      tester,
    ) async {
      final realtime = FakeRealtimeService();
      await _pumpApp(
        tester,
        realtime: realtime,
        circles: _familyCircle(),
        challenges: _stepsChallenge(),
      );
      await _openChallenge(tester);
      expect(realtime.channels, contains('challenge.30'));

      final me = find.text('Sari Wulandari (kamu)');
      final budi = find.text('Budi Santoso');
      await _scrollTo(tester, budi);
      expect(tester.getTopLeft(me).dy, lessThan(tester.getTopLeft(budi).dy));
      expect(
        find.textContaining('Peringkat berubah langsung saat peserta mencatat'),
        findsOneWidget,
      );

      realtime.emit('challenge.30', 'LeaderboardUpdated', _budiOvertakes());
      await tester.pumpAndSettle();

      expect(find.text('6.200'), findsOneWidget);
      expect(tester.getTopLeft(budi).dy, lessThan(tester.getTopLeft(me).dy));
    });

    testWidgets('kembali dari layar → channel tantangan dilepas', (
      tester,
    ) async {
      final realtime = FakeRealtimeService();
      await _pumpApp(
        tester,
        realtime: realtime,
        circles: _familyCircle(),
        challenges: _stepsChallenge(),
      );
      await _openChallenge(tester);
      expect(realtime.channels, contains('challenge.30'));

      await tester.tap(find.byTooltip('Kembali'));
      await tester.pumpAndSettle();

      expect(realtime.channels, isNot(contains('challenge.30')));
      expect(realtime.channels, contains('circle.7'));
    });

    testWidgets('tanpa WebSocket → tanpa badge Live, petunjuk tarik-segarkan', (
      tester,
    ) async {
      await _pumpApp(
        tester,
        realtime: FakeRealtimeService(status: RealtimeStatus.offline),
        circles: _familyCircle(),
        challenges: _stepsChallenge(),
      );
      await _openChallenge(tester);
      await _scrollTo(tester, find.textContaining('Progres dihitung'));

      expect(find.text('Live'), findsNothing);
      expect(
        find.textContaining('Tarik ke bawah untuk memperbarui.'),
        findsOneWidget,
      );
    });
  });

  group('Pantau Pendamping (S12)', () {
    testWidgets('MedicationStatusChanged → status dosis berubah langsung', (
      tester,
    ) async {
      final realtime = FakeRealtimeService();
      await _pumpApp(tester, realtime: realtime, circles: _caregiverCircle());
      await _openCaregiver(tester);
      expect(realtime.channels, contains('caregiver.2'));
      expect(find.text('1 dari 2 dosis diminum'), findsOneWidget);
      expect(find.text('Live'), findsOneWidget);

      realtime.emit('caregiver.2', 'MedicationStatusChanged', {
        'patient_id': 2,
        'dose': doseJson(id: 2, hour: 19, name: 'Metformin'),
      });
      await tester.pumpAndSettle();

      expect(find.text('2 dari 2 dosis diminum'), findsOneWidget);
      expect(find.text('Diminum'), findsNWidgets(2));
      expect(
        find.text(
          'Status berubah langsung saat Budi Santoso menandai obat atau saat '
          'dosis terlewat.',
        ),
        findsOneWidget,
      );

      await tester.tap(find.byTooltip('Kembali'));
      await tester.pumpAndSettle();
      expect(realtime.channels, isNot(contains('caregiver.2')));
    });
  });

  group('Aksesibilitas Fase 5', () {
    for (final mode in [ThemeMode.light, ThemeMode.dark]) {
      testWidgets('Feed, Leaderboard, Pendamping saat Live (tema '
          '${mode.name})', (tester) async {
        final realtime = FakeRealtimeService();
        final circles = _caregiverCircle()
          ..activities[7] = [testActivity(id: 2)];
        await _pumpApp(
          tester,
          realtime: realtime,
          circles: circles,
          challenges: _stepsChallenge(),
          theme: mode,
        );
        await _scrollTo(tester, find.text('Aktivitas'));
        realtime.emit('circle.7', 'ActivityCreated', activityJson(id: 9));
        await tester.pumpAndSettle();
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));

        await _openChallenge(tester);
        realtime.emit('challenge.30', 'LeaderboardUpdated', _budiOvertakes());
        await tester.pumpAndSettle();
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        await tester.tap(find.byTooltip('Kembali'));
        await tester.pumpAndSettle();

        await _openCaregiver(tester);
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
      });
    }

    testWidgets('kurangi animasi → pembaruan tampil tanpa animasi', (
      tester,
    ) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      final realtime = FakeRealtimeService();
      await _pumpApp(tester, realtime: realtime, circles: _familyCircle());
      await _scrollTo(tester, find.text('Aktivitas'));

      realtime.emit(
        'circle.7',
        'ActivityCreated',
        activityJson(id: 9, message: 'Budi Santoso minum obat pagi'),
      );
      await tester.pump();

      expect(find.text('Budi Santoso minum obat pagi'), findsOneWidget);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('font sistem 130% tanpa overflow', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final realtime = FakeRealtimeService();

      await _pumpApp(
        tester,
        realtime: realtime,
        circles: _caregiverCircle(),
        challenges: _stepsChallenge(),
      );
      // Urutan sesuai posisi di layar Circle (atas → bawah).
      await _openCaregiver(tester);
      await tester.tap(find.byTooltip('Kembali'));
      await tester.pumpAndSettle();
      await _openChallenge(tester);
      realtime.emit('challenge.30', 'LeaderboardUpdated', _budiOvertakes());
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Kembali'));
      await tester.pumpAndSettle();
      await _scrollTo(tester, find.text('Aktivitas'));
      expect(find.text('Live'), findsOneWidget);

      expect(tester.takeException(), isNull);
    });
  });
}
