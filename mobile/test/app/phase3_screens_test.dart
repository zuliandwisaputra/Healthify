import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healthify/main.dart';
import 'package:healthify/models/challenge.dart';
import 'package:healthify/models/circle.dart';
import 'package:healthify/models/medication.dart';
import 'package:healthify/models/server_status.dart';
import 'package:healthify/repositories/system_repo.dart';
import 'package:healthify/screens/shell/home_shell.dart';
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

/// Aplikasi lengkap (sudah login) lalu buka tab Circle.
Future<void> _pumpCircle(
  WidgetTester tester, {
  required FakeCircleRepository circles,
  FakeChallengeRepository? challenges,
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
      circleRepository: circles,
      challengeRepository: challenges ?? FakeChallengeRepository(),
      permissionService: FakePermissionService(),
      stepCounter: FakeStepCounter(),
      notificationRepository: FakeNotificationRepository(),
      pushService: FakePushService(),
      splashMinDuration: Duration.zero,
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(
    find.descendant(of: find.byType(AppTabBar), matching: find.text('Circle')),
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

/// Circle "Keluarga Wulandari" (saya pemilik + Budi) dengan feed & tantangan.
FakeCircleRepository _familyCircle({bool iAmOwner = true}) =>
    FakeCircleRepository()
      ..circles[7] = testCircle(iAmOwner: iAmOwner)
      ..activities[7] = [
        testActivity(id: 2),
        testActivity(
          id: 1,
          type: ActivityType.nudge,
          message: 'Budi Santoso mencolek Sari Wulandari',
          note: 'Ayo jalan sore!',
        ),
      ];

FakeChallengeRepository _stepsChallenge({bool joined = false}) =>
    FakeChallengeRepository()
      ..challenges[30] = testChallenge(joined: joined, participantCount: 1)
      ..entries[30] = [
        const LeaderboardEntry(
          rank: 1,
          userId: 2,
          name: 'Budi Santoso',
          totalProgress: 25300,
          daysMet: 3,
          isMe: false,
        ),
      ];

void main() {
  setUpAll(() => initializeDateFormatting('id'));

  group('Circle (S7)', () {
    testWidgets('belum punya circle → buat circle baru', (tester) async {
      final circles = FakeCircleRepository();
      await _pumpCircle(tester, circles: circles);

      expect(find.text('Belum punya circle'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Buat circle'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextFormField), 'Keluarga Kecil');
      await tester.tap(find.bySemanticsLabel('Ikon Olahraga'));
      await tester.tap(find.widgetWithText(FilledButton, 'Buat circle'));
      await tester.pumpAndSettle();

      expect(circles.circles.values.single.icon, 'sports');
      expect(find.text('Keluarga Kecil'), findsOneWidget);
      expect(find.text('Anggota hari ini'), findsOneWidget);
      expect(find.text('Sari Wulandari'), findsOneWidget);
    });

    testWidgets('gabung dengan kode: salah → pesan, benar → masuk circle', (
      tester,
    ) async {
      final circles = FakeCircleRepository()
        ..joinable['ABC234'] = testCircle(
          id: 8,
          name: 'Geng Lari',
          iAmOwner: false,
        );
      await _pumpCircle(tester, circles: circles);

      await tester.tap(find.text('Gabung dengan kode'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'zzz999');
      await tester.tap(find.widgetWithText(FilledButton, 'Gabung'));
      await tester.pumpAndSettle();
      expect(
        find.text('Kode undangan tidak ditemukan. Periksa lagi kodenya.'),
        findsOneWidget,
      );

      await tester.enterText(find.byType(TextField), 'abc-234');
      expect(find.text('ABC234'), findsOneWidget, reason: 'huruf besar');
      await tester.tap(find.widgetWithText(FilledButton, 'Gabung'));
      await tester.pumpAndSettle();

      expect(find.text('Berhasil bergabung ke Geng Lari.'), findsOneWidget);
      expect(find.text('Geng Lari'), findsOneWidget);
      expect(find.text('Budi Santoso'), findsOneWidget);
    });

    testWidgets('anggota menampilkan data yang dibagikan & bisa dicolek', (
      tester,
    ) async {
      final circles = _familyCircle();
      await _pumpCircle(
        tester,
        circles: circles,
        challenges: _stepsChallenge(),
      );

      expect(find.text('Keluarga Wulandari'), findsOneWidget);
      expect(find.text('9.100 langkah'), findsOneWidget);
      expect(find.text('Skor 81'), findsOneWidget);
      expect(find.text('Pemilik'), findsOneWidget);

      await tester.tap(find.text('Colek'));
      await tester.pumpAndSettle();
      expect(find.text('Colek Budi'), findsOneWidget);
      await tester.tap(find.text('Ayo jalan kaki sebentar!'));
      await tester.pumpAndSettle();

      expect(find.text('Colekan terkirim ke Budi.'), findsOneWidget);
      expect(circles.nudges.single.message, 'Ayo jalan kaki sebentar!');
    });

    testWidgets('feed menampilkan aktivitas & pesan colek', (tester) async {
      await _pumpCircle(
        tester,
        circles: _familyCircle(),
        challenges: _stepsChallenge(),
      );

      await _scrollTo(tester, find.text('"Ayo jalan sore!"'));
      expect(
        find.text('Budi Santoso mencapai 8.000 langkah hari ini'),
        findsOneWidget,
      );
      expect(find.text('5 mnt lalu'), findsNWidgets(2));
    });

    testWidgets('pendamping: buka status obat orang yang didampingi', (
      tester,
    ) async {
      final circles = FakeCircleRepository()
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
      await _pumpCircle(tester, circles: circles);

      await _scrollTo(tester, find.text('Kamu mendampingi'));
      await tester.tap(find.text('Lihat status obat hari ini'));
      await tester.pumpAndSettle();

      expect(find.text('Pendampingan obat'), findsOneWidget);
      expect(find.text('1 dari 2 dosis diminum'), findsOneWidget);
      expect(find.text('Metformin'), findsOneWidget);
      expect(find.text('Diminum'), findsOneWidget);
    });
  });

  group('Tantangan (S9)', () {
    testWidgets('kartu tantangan → leaderboard → ikut', (tester) async {
      final challenges = _stepsChallenge();
      await _pumpCircle(
        tester,
        circles: _familyCircle(),
        challenges: challenges,
      );

      await _scrollTo(tester, find.text('7 hari 8.000 langkah'));
      await tester.tap(find.text('7 hari 8.000 langkah'));
      await tester.pumpAndSettle();

      expect(find.text('Peringkat'), findsOneWidget);
      expect(find.text('3/3 hari target tercapai'), findsOneWidget);
      expect(find.text('25.300'), findsOneWidget);

      await tester.tap(find.text('Ikut tantangan'));
      await tester.pumpAndSettle();

      expect(find.text('Kamu ikut tantangan. Semangat!'), findsOneWidget);
      expect(find.text('Sari Wulandari (kamu)'), findsOneWidget);
      expect(find.text('Progres kamu'), findsOneWidget);
      expect(challenges.challenges[30]!.joined, isTrue);
    });

    testWidgets('buat tantangan dari tab Circle', (tester) async {
      final challenges = FakeChallengeRepository();
      await _pumpCircle(
        tester,
        circles: _familyCircle(),
        challenges: challenges,
      );

      await _scrollTo(
        tester,
        find.widgetWithText(FilledButton, 'Buat tantangan'),
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Buat tantangan'));
      await tester.pumpAndSettle();

      expect(find.text('7 hari 8.000 langkah'), findsOneWidget);
      await tester.tap(find.text('Minum air'));
      await tester.pumpAndSettle();
      expect(
        find.text('7 hari minum 2.000 ml'),
        findsOneWidget,
        reason: 'judul otomatis ikut jenis tantangan',
      );

      await _scrollTo(
        tester,
        find.widgetWithText(FilledButton, 'Buat tantangan'),
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Buat tantangan'));
      await tester.pumpAndSettle();

      final input = challenges.lastInput!;
      expect(input.metric, ChallengeMetric.water);
      expect(input.dailyTarget, 2000);
      expect(input.endDate.difference(input.startDate).inDays, 6);
      expect(find.text('Tantangan'), findsOneWidget, reason: 'layar S9');
      expect(find.text('7 hari minum 2.000 ml'), findsOneWidget);
    });
  });

  group('Detail circle (S8)', () {
    testWidgets('kode undangan, privasi berbagi, keluarkan anggota', (
      tester,
    ) async {
      final copied = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied.add((call.arguments as Map)['text'] as String);
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      final circles = _familyCircle();
      await _pumpCircle(tester, circles: circles);

      await tester.tap(find.byTooltip('Kelola circle'));
      await tester.pumpAndSettle();

      expect(find.text('K7Q2MX'), findsOneWidget);
      await tester.tap(find.text('Salin kode'));
      await tester.pumpAndSettle();
      expect(copied, ['K7Q2MX']);
      expect(find.text('Kode K7Q2MX disalin.'), findsOneWidget);

      await _scrollTo(tester, find.widgetWithText(FilterChip, 'Air'));
      await tester.tap(find.widgetWithText(FilterChip, 'Air'));
      await tester.pumpAndSettle();
      expect(circles.shared, contains(SharedMetric.water));

      await _scrollTo(
        tester,
        find.byTooltip('Keluarkan Budi Santoso'),
        delta: -200,
      );
      await tester.tap(find.byTooltip('Keluarkan Budi Santoso'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Keluarkan'));
      await tester.pumpAndSettle();

      expect(find.text('Budi Santoso dikeluarkan.'), findsOneWidget);
      expect(circles.removed.single, (circleId: 7, userId: 2));
    });

    testWidgets('anggota biasa: atur pendamping untuk diri sendiri', (
      tester,
    ) async {
      final circles = _familyCircle(iAmOwner: false);
      await _pumpCircle(tester, circles: circles);
      await tester.tap(find.byTooltip('Kelola circle'));
      await tester.pumpAndSettle();

      expect(find.byTooltip('Keluarkan Budi Santoso'), findsNothing);
      await _scrollTo(tester, find.text('Atur'));
      await tester.tap(find.text('Atur'));
      await tester.pumpAndSettle();

      await tester.tap(find.byType(DropdownButtonFormField<int>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Budi Santoso').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Simpan pendamping'));
      await tester.pumpAndSettle();

      final link = circles.circles[7]!.caregivers.single;
      expect((link.caregiverId, link.patientId), (2, 1));
      expect(find.text('Didampingi Budi Santoso'), findsOneWidget);
    });

    testWidgets('anggota biasa bisa keluar dari circle', (tester) async {
      final circles = _familyCircle(iAmOwner: false);
      await _pumpCircle(tester, circles: circles);
      await tester.tap(find.byTooltip('Kelola circle'));
      await tester.pumpAndSettle();

      await _scrollTo(tester, find.text('Keluar dari circle'));
      await tester.tap(find.text('Keluar dari circle'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Keluar'));
      await tester.pumpAndSettle();

      expect(find.text('Kamu keluar dari Keluarga Wulandari.'), findsOneWidget);
      expect(find.text('Belum punya circle'), findsOneWidget);
    });
  });

  group('Aksesibilitas Fase 3', () {
    for (final mode in [ThemeMode.light, ThemeMode.dark]) {
      testWidgets('Circle, Detail, Tantangan (tema ${mode.name})', (
        tester,
      ) async {
        await _pumpCircle(
          tester,
          circles: _familyCircle(),
          challenges: _stepsChallenge(joined: true),
          theme: mode,
        );
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));

        await tester.tap(find.byTooltip('Kelola circle'));
        await tester.pumpAndSettle();
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));

        await _scrollTo(tester, find.text('7 hari 8.000 langkah'));
        await tester.tap(find.text('7 hari 8.000 langkah'));
        await tester.pumpAndSettle();
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
      });
    }

    testWidgets('font sistem 130% tanpa overflow', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await _pumpCircle(
        tester,
        circles: _familyCircle()
          ..circles[8] = testCircle(id: 8, name: 'Geng Lari Pagi'),
        challenges: _stepsChallenge(joined: true),
      );
      await tester.tap(find.text('Colek'));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(200, 100));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Kelola circle'));
      await tester.pumpAndSettle();
      await _scrollTo(tester, find.text('7 hari 8.000 langkah'));
      await tester.tap(find.text('7 hari 8.000 langkah'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });
  });
}
