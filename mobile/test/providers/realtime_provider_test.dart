import 'package:flutter_test/flutter_test.dart';
import 'package:healthify/core/load_state.dart';
import 'package:healthify/core/realtime_service.dart';
import 'package:healthify/models/challenge.dart';
import 'package:healthify/models/circle.dart';
import 'package:healthify/models/medication.dart';
import 'package:healthify/providers/auth_provider.dart';
import 'package:healthify/providers/circle_provider.dart';
import 'package:healthify/providers/medication_provider.dart';

import '../helpers/fakes.dart';

/// WebSocket (Fase 5): event Reverb diteruskan ke CircleProvider &
/// MedicationProvider (PRD bagian 8).
void main() {
  late FakeRealtimeService realtime;
  late FakeCircleRepository circles;
  late FakeChallengeRepository challenges;
  late CircleProvider provider;

  /// Login sebagai user id 1 (seperti ChangeNotifierProxyProvider di main).
  Future<AuthProvider> login(void Function(AuthProvider auth) update) async {
    final prefs = await createTestPrefs();
    await prefs.saveAuthToken('1|token');
    await prefs.saveUserProfile(testUser(profileCompleted: true));
    final auth = AuthProvider(
      repository: FakeAuthRepository(me: testUser(profileCompleted: true)),
      prefs: prefs,
      splashMinDuration: Duration.zero,
    );
    auth.addListener(() => update(auth));
    update(auth);
    await auth.init();
    await pumpEventQueue();
    return auth;
  }

  setUp(() {
    realtime = FakeRealtimeService();
    circles = FakeCircleRepository()
      ..circles[7] = testCircle()
      ..circles[8] = testCircle(id: 8, name: 'Geng Lari', iAmOwner: false)
      ..activities[7] = [testActivity(id: 2), testActivity(id: 1)];
    challenges = FakeChallengeRepository()
      ..challenges[30] = testChallenge()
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
    provider = CircleProvider(
      circleRepository: circles,
      challengeRepository: challenges,
      realtime: realtime,
    );
  });

  group('Circle Feed (S7)', () {
    test('semua circle saya didengarkan setelah daftar dimuat', () async {
      await login(provider.updateAuth);

      expect(realtime.channels, {'circle.7', 'circle.8'});
    });

    test('ActivityCreated → feed bertambah di atas, tanpa duplikat', () async {
      await login(provider.updateAuth);
      var notified = 0;
      provider.addListener(() => notified++);

      realtime.emit('circle.7', 'ActivityCreated', activityJson(id: 9));
      realtime.emit('circle.7', 'ActivityCreated', activityJson(id: 9));

      expect(provider.feed(7).map((a) => a.id), [9, 2, 1]);
      expect(provider.feed(7).first.userName, 'Budi Santoso');
      expect(provider.arrivedLive(9), isTrue);
      expect(provider.arrivedLive(2), isFalse);
      expect(notified, 1);
    });

    test('feed circle yang belum dibuka tidak diisi dari event', () async {
      await login(provider.updateAuth);

      realtime.emit(
        'circle.8',
        'ActivityCreated',
        activityJson(id: 40, circleId: 8),
      );

      expect(provider.feed(8), isEmpty);
    });

    test('MemberJoined → daftar anggota dimuat ulang', () async {
      await login(provider.updateAuth);
      final before = circles.fetchCircleCalls;

      realtime.emit('circle.7', 'MemberJoined', {
        'circle_id': 7,
        'member': {'id': 9, 'name': 'Rina', 'avatar_url': null},
      });
      await pumpEventQueue();

      expect(circles.fetchCircleCalls, before + 1);
    });

    test('NudgeSent untuk saya → toast; untuk orang lain → tidak', () async {
      await login(provider.updateAuth);
      final alerts = <NudgeAlert>[];
      final sub = provider.nudgeAlerts.listen(alerts.add);
      addTearDown(sub.cancel);

      Map<String, dynamic> nudge(int to) => {
        'id': 1,
        'circle_id': 7,
        'circle_name': 'Keluarga Wulandari',
        'from': {'id': 2, 'name': 'Budi Santoso'},
        'to_user_id': to,
        'message': 'Ayo jalan sore!',
      };
      realtime.emit('circle.7', 'NudgeSent', nudge(1));
      realtime.emit('circle.7', 'NudgeSent', nudge(3));
      await pumpEventQueue();

      expect(alerts, hasLength(1));
      expect(alerts.single.fromName, 'Budi Santoso');
      expect(alerts.single.message, 'Ayo jalan sore!');
      expect(alerts.single.circleId, 7);
    });

    test('event rusak diabaikan tanpa error', () async {
      await login(provider.updateAuth);

      realtime.emit('circle.7', 'ActivityCreated', {'circle_id': 7});
      realtime.emit('circle.7', 'NudgeSent', {'circle_id': 7, 'to_user_id': 1});

      expect(provider.feed(7), hasLength(2));
    });

    test('keluar circle → channel-nya ditinggalkan', () async {
      await login(provider.updateAuth);

      await provider.leaveCircle(8);

      expect(realtime.channels, {'circle.7'});
    });
  });

  group('Leaderboard (S9)', () {
    test(
      'LeaderboardUpdated → urutan baru, baris saya & yang berubah ditandai',
      () async {
        await login(provider.updateAuth);
        await provider.loadLeaderboard(30);
        provider.watchChallenge(30);

        realtime.emit('challenge.30', 'LeaderboardUpdated', {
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
        });

        final board = provider.leaderboard(30).value!;
        expect(board.entries.map((e) => e.name), [
          'Budi Santoso',
          'Sari Wulandari',
        ]);
        expect(board.entries.map((e) => e.isMe), [false, true]);
        expect(board.challenge.title, testChallenge().title);
        // Budi naik (progres berubah), Sari turun peringkat.
        expect(provider.leaderboardChanges(30), {1, 2});
      },
    );

    test('layar ditutup → channel tantangan ditinggalkan', () async {
      await login(provider.updateAuth);
      provider
        ..watchChallenge(30)
        ..watchChallenge(30);
      expect(realtime.listenerCount('challenge.30'), 2);

      provider.unwatchChallenge(30);
      expect(realtime.channels, contains('challenge.30'));
      provider.unwatchChallenge(30);
      expect(realtime.channels, isNot(contains('challenge.30')));
    });
  });

  group('Pantau Pendamping (S12)', () {
    setUp(() {
      circles.patients[5] = PatientToday(
        patientId: 5,
        name: 'Bu Sari',
        doses: [testDose(id: 1, hour: 7), testDose(id: 2, hour: 19)],
      );
    });

    test('MedicationStatusChanged → status dosis berubah', () async {
      await login(provider.updateAuth);
      await provider.loadPatient(5);
      provider.watchPatient(5);
      expect(realtime.channels, contains('caregiver.5'));

      realtime.emit('caregiver.5', 'MedicationStatusChanged', {
        'patient_id': 5,
        'dose': doseJson(id: 1),
      });

      final today = provider.patient(5).value!;
      expect(today.doses.first.status, DoseStatus.taken);
      expect(today.taken, 1);
      expect(provider.doseChangedLive(1), isTrue);
      expect(provider.doseChangedLive(2), isFalse);
    });

    test('dosis yang belum dikenal → daftar diambil ulang', () async {
      await login(provider.updateAuth);
      await provider.loadPatient(5);
      provider.watchPatient(5);
      final before = circles.fetchPatientCalls;

      realtime.emit('caregiver.5', 'MedicationStatusChanged', {
        'patient_id': 5,
        'dose': doseJson(id: 99),
      });
      await pumpEventQueue();

      expect(circles.fetchPatientCalls, before + 1);
    });
  });

  group('Koneksi', () {
    test('tersambung ulang → feed, anggota, leaderboard & dosis diambil '
        'ulang', () async {
      circles.patients[5] = PatientToday(
        patientId: 5,
        name: 'Bu Sari',
        doses: [testDose()],
      );
      await login(provider.updateAuth);
      await provider.loadLeaderboard(30);
      await provider.loadPatient(5);
      provider
        ..watchChallenge(30)
        ..watchPatient(5);
      final feedCalls = circles.fetchActivitiesCalls;
      final boardCalls = challenges.fetchLeaderboardCalls;
      final patientCalls = circles.fetchPatientCalls;

      realtime.reconnect();
      await pumpEventQueue();

      expect(circles.fetchActivitiesCalls, feedCalls + 1);
      expect(challenges.fetchLeaderboardCalls, boardCalls + 1);
      expect(circles.fetchPatientCalls, patientCalls + 1);
    });

    test('status koneksi → penanda Live ikut berubah', () async {
      await login(provider.updateAuth);
      expect(provider.isLive, isTrue);
      var notified = 0;
      provider.addListener(() => notified++);

      realtime.status = RealtimeStatus.offline;
      await pumpEventQueue();

      expect(provider.isLive, isFalse);
      expect(notified, greaterThan(0));
    });

    test('logout → semua channel ditinggalkan', () async {
      final auth = await login(provider.updateAuth);
      provider.watchChallenge(30);
      expect(realtime.channels, isNotEmpty);

      await auth.logout();
      await pumpEventQueue();

      expect(realtime.channels, isEmpty);
    });

    test('tanpa WebSocket (offline) provider tetap jalan lewat REST', () async {
      final offline = CircleProvider(
        circleRepository: circles,
        challengeRepository: challenges,
      );
      await offline.load();

      expect(offline.isLive, isFalse);
      expect(offline.detail(7).state, LoadState.ready);
    });
  });

  group('MedicationProvider', () {
    late FakeMedicationRepository repo;
    late MedicationProvider meds;

    setUp(() {
      repo = FakeMedicationRepository()
        ..doses = [testDose(id: 1, hour: 7), testDose(id: 2, hour: 19)];
      meds = MedicationProvider(repository: repo, realtime: realtime);
    });

    test('login → channel status obat saya sendiri didengarkan', () async {
      await login(meds.updateAuth);

      expect(realtime.channels, {'caregiver.1'});
    });

    test(
      'scheduler menandai terlewat → dosis di HP saya ikut berubah',
      () async {
        await login(meds.updateAuth);

        realtime.emit('caregiver.1', 'MedicationStatusChanged', {
          'patient_id': 1,
          'dose': doseJson(id: 1, status: 'missed'),
        });

        expect(meds.todayDoses.first.status, DoseStatus.missed);
        expect(meds.adherence, (taken: 0, total: 2));
      },
    );

    test('tersambung ulang → dosis hari ini diambil ulang', () async {
      await login(meds.updateAuth);
      final before = repo.fetchDosesCalls;

      realtime.reconnect();
      await pumpEventQueue();

      expect(repo.fetchDosesCalls, before + 1);
    });

    test('logout → channel dilepas', () async {
      final auth = await login(meds.updateAuth);

      await auth.logout();
      await pumpEventQueue();

      expect(realtime.channels, isEmpty);
    });
  });
}
