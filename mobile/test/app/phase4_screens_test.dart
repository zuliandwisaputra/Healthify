import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healthify/main.dart';
import 'package:healthify/models/app_notification.dart';
import 'package:healthify/models/server_status.dart';
import 'package:healthify/repositories/system_repo.dart';
import 'package:healthify/screens/notifications/notifications_screen.dart';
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

/// Aplikasi lengkap (sudah login) dengan Kotak Notifikasi palsu.
Future<void> _pumpApp(
  WidgetTester tester, {
  required FakeNotificationRepository notifications,
  FakePushService? push,
  ThemeMode theme = ThemeMode.light,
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
      circleRepository: FakeCircleRepository(),
      challengeRepository: FakeChallengeRepository(),
      permissionService: FakePermissionService(),
      stepCounter: FakeStepCounter(),
      notificationRepository: notifications,
      pushService: push ?? FakePushService(),
      splashMinDuration: Duration.zero,
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _openInbox(WidgetTester tester) async {
  await tester.tap(find.byTooltip(RegExp('^Kotak notifikasi')));
  await tester.pumpAndSettle();
}

FakeNotificationRepository _inbox() {
  final now = DateTime.now();
  return FakeNotificationRepository()
    ..items = [
      testNotification(
        id: 3,
        kind: NotificationKind.medicationReminder,
        title: 'Waktunya minum obat pagi',
        body: 'Jadwal 07.00. Ketuk untuk menandai sudah diminum.',
        route: '/medication',
        createdAt: now.subtract(const Duration(minutes: 1)),
      ),
      testNotification(
        id: 2,
        title: 'Budi mencolekmu',
        createdAt: now.subtract(const Duration(minutes: 2)),
      ),
      testNotification(
        id: 1,
        kind: NotificationKind.memberJoined,
        title: 'Anggota baru di Keluarga',
        body: 'Rina bergabung. Yuk sapa dan saling semangati!',
        route: '/circle/7',
        createdAt: now.subtract(const Duration(days: 1)),
        read: true,
      ),
    ];
}

void main() {
  setUpAll(() => initializeDateFormatting('id'));

  testWidgets('lonceng menampilkan jumlah belum dibaca → Kotak Notifikasi', (
    tester,
  ) async {
    await _pumpApp(tester, notifications: _inbox());

    expect(find.byTooltip('Kotak notifikasi, 2 belum dibaca'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);

    await _openInbox(tester);

    expect(find.byType(NotificationsScreen), findsOneWidget);
    expect(find.text('2 belum dibaca'), findsOneWidget);
    expect(find.text('Hari ini'), findsOneWidget);
    expect(find.text('Kemarin'), findsOneWidget);
    expect(find.text('Budi mencolekmu'), findsOneWidget);
    expect(find.textContaining('· Baru'), findsNWidgets(2));
  });

  testWidgets('ketuk notifikasi → ditandai dibaca & layar tujuannya dibuka', (
    tester,
  ) async {
    final repo = _inbox();
    await _pumpApp(tester, notifications: repo);
    await _openInbox(tester);

    await tester.tap(find.text('Waktunya minum obat pagi'));
    await tester.pumpAndSettle();

    expect(repo.markedRead, [3]);
    expect(find.text('Belum ada obat').hitTestable(), findsOneWidget);
    expect(find.byTooltip('Kotak notifikasi, 1 belum dibaca'), findsNothing);
  });

  testWidgets('tandai semua dibaca → badge hilang', (tester) async {
    final repo = _inbox();
    await _pumpApp(tester, notifications: repo);
    await _openInbox(tester);

    await tester.tap(find.text('Tandai semua dibaca'));
    await tester.pumpAndSettle();

    expect(repo.markAllCalls, 1);
    expect(find.text('Semua sudah dibaca'), findsOneWidget);
    expect(find.textContaining('· Baru'), findsNothing);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Kotak notifikasi'), findsOneWidget);
  });

  testWidgets('geser untuk hapus, bisa diurungkan', (tester) async {
    final repo = _inbox();
    await _pumpApp(tester, notifications: repo);
    await _openInbox(tester);

    await tester.drag(find.text('Budi mencolekmu'), const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(find.text('Budi mencolekmu'), findsNothing);
    expect(find.text('1 belum dibaca'), findsOneWidget);

    await tester.tap(find.text('Urungkan'));
    await tester.pumpAndSettle();
    expect(find.text('Budi mencolekmu'), findsOneWidget);
    expect(repo.deleted, isEmpty);

    await tester.drag(find.text('Budi mencolekmu'), const Offset(500, 0));
    await tester.pumpAndSettle();
    // SnackBar hilang sendiri → baru dihapus di server.
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(repo.deleted, [2]);
    expect(find.text('Budi mencolekmu'), findsNothing);
  });

  testWidgets('kotak kosong menampilkan penjelasan', (tester) async {
    await _pumpApp(tester, notifications: FakeNotificationRepository());
    await _openInbox(tester);

    expect(find.text('Belum ada notifikasi'), findsOneWidget);
  });

  testWidgets('notifikasi di HP diketuk → aplikasi membuka rutenya', (
    tester,
  ) async {
    final repo = _inbox();
    final push = FakePushService();
    await _pumpApp(tester, notifications: repo, push: push);

    push.tapNotification('/home/notifications', notificationId: 2);
    await tester.pumpAndSettle();

    expect(find.byType(NotificationsScreen), findsOneWidget);
    expect(repo.markedRead, [2]);
    expect(find.text('1 belum dibaca'), findsOneWidget);
  });

  group('Aksesibilitas', () {
    for (final mode in [ThemeMode.light, ThemeMode.dark]) {
      testWidgets('Beranda & Kotak Notifikasi (tema ${mode.name})', (
        tester,
      ) async {
        await _pumpApp(tester, notifications: _inbox(), theme: mode);
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));

        await _openInbox(tester);
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
      });
    }

    testWidgets('font sistem 130% tanpa overflow', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await _pumpApp(tester, notifications: _inbox());
      await _openInbox(tester);

      expect(tester.takeException(), isNull);
    });
  });
}
