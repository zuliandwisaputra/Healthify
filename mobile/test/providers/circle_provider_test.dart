import 'package:flutter_test/flutter_test.dart';
import 'package:healthify/core/date_utils.dart';
import 'package:healthify/core/load_state.dart';
import 'package:healthify/models/challenge.dart';
import 'package:healthify/models/circle.dart';
import 'package:healthify/providers/circle_provider.dart';

import '../helpers/fakes.dart';

void main() {
  late FakeCircleRepository circles;
  late FakeChallengeRepository challenges;
  late CircleProvider provider;

  setUp(() {
    circles = FakeCircleRepository()
      ..circles[7] = testCircle()
      ..activities[7] = [testActivity(id: 2), testActivity(id: 1)];
    challenges = FakeChallengeRepository()
      ..challenges[30] = testChallenge()
      ..challenges[31] = testChallenge(
        id: 31,
        title: 'Minum 2 liter',
        metric: ChallengeMetric.water,
        status: ChallengeStatus.upcoming,
      );
    provider = CircleProvider(
      circleRepository: circles,
      challengeRepository: challenges,
    );
  });

  test('memuat daftar circle lalu detail circle pertama', () async {
    await provider.load();

    expect(provider.state, LoadState.ready);
    expect(provider.selectedCircle?.id, 7);
    final detail = provider.detail(7);
    expect(detail.state, LoadState.ready);
    expect(detail.value!.members, hasLength(2));
    expect(provider.feed(7), hasLength(2));
    expect(provider.challengesOf(7), hasLength(2));
    expect(provider.featuredChallenge(7)?.id, 30, reason: 'yang berjalan');
  });

  test('buat circle → langsung dipilih & muncul di daftar', () async {
    await provider.load();

    final id = await provider.createCircle(
      name: ' Teman Kantor ',
      icon: 'work',
    );
    await pumpEventQueue();

    expect(id, isNotNull);
    expect(provider.selectedCircle?.id, id);
    expect(provider.circles.map((c) => c.name), contains('Teman Kantor'));
    expect(provider.detail(id!).value?.isOwner, isTrue);
  });

  test('gabung dengan kode salah → pesan dari server', () async {
    await provider.load();

    final id = await provider.joinCircle('ZZZZZZ');

    expect(id, isNull);
    expect(provider.errorMessage, contains('Kode undangan tidak ditemukan'));
    expect(provider.circles, hasLength(1));
  });

  test('gabung dengan kode benar → circle baru terpilih', () async {
    circles.joinable['ABC234'] = testCircle(
      id: 8,
      name: 'Geng Lari',
      iAmOwner: false,
    );
    await provider.load();

    final id = await provider.joinCircle('abc234');
    await pumpEventQueue();

    expect(id, 8);
    expect(provider.circles, hasLength(2));
    expect(provider.selectedCircle?.name, 'Geng Lari');
    expect(provider.detail(8).value?.isOwner, isFalse);
  });

  test('keluar dari circle → circle hilang dari daftar', () async {
    await provider.load();

    expect(await provider.leaveCircle(7), isTrue);

    expect(circles.removed.single, (circleId: 7, userId: 1));
    expect(provider.circles, isEmpty);
    expect(provider.selectedCircle, isNull);
  });

  test('colek → sisa colek berkurang; ke-4 kali ditolak', () async {
    await provider.load();
    CircleMember budi() => provider.detail(7).value!.memberById(2)!;

    expect(await provider.nudge(7, budi(), message: 'Ayo jalan sore!'), isTrue);
    expect(budi().nudgesLeft, 2);
    await provider.nudge(7, budi());
    await provider.nudge(7, budi());
    expect(budi().nudgesLeft, 0);

    expect(await provider.nudge(7, budi()), isFalse);
    expect(provider.errorMessage, contains('3 kali'));
    expect(circles.nudges.first.message, 'Ayo jalan sore!');
  });

  test('pendamping ditetapkan lalu dicabut', () async {
    await provider.load();

    expect(
      await provider.assignCaregiver(7, caregiverId: 1, patientId: 2),
      isTrue,
    );
    final link = provider.detail(7).value!.caregivers.single;
    expect(link.patientName, 'Budi Santoso');
    expect(provider.detail(7).value!.patientsOf(1), hasLength(1));

    expect(await provider.removeCaregiver(7, link), isTrue);
    expect(provider.detail(7).value!.caregivers, isEmpty);
  });

  test(
    'privasi: ubah metrik dibagikan (optimistis, dikembalikan jika gagal)',
    () async {
      await provider.load();
      await provider.loadSharedMetrics();
      expect(provider.sharedMetrics, SharedMetric.defaults);

      expect(await provider.setMetricShared(SharedMetric.water, true), isTrue);
      expect(circles.shared, contains(SharedMetric.water));

      circles.error = offlineError;
      expect(
        await provider.setMetricShared(SharedMetric.steps, false),
        isFalse,
      );
      expect(provider.sharedMetrics, contains(SharedMetric.steps));
      expect(provider.errorMessage, 'Tidak bisa terhubung ke server.');
    },
  );

  test('tantangan: buat, keluar, ikut lagi, hapus', () async {
    await provider.load();
    final created = await provider.createChallenge(
      ChallengeInput(
        circleId: 7,
        title: 'Jalan pagi',
        metric: ChallengeMetric.steps,
        dailyTarget: 6000,
        startDate: dateOnly(DateTime.now()),
        durationDays: 5,
      ),
    );
    expect(created, isNotNull);
    expect(
      challenges.lastInput?.endDate
          .difference(challenges.lastInput!.startDate)
          .inDays,
      4,
    );
    expect(provider.challengesOf(7).map((c) => c.id), contains(created!.id));

    expect(await provider.leaveChallenge(created), isTrue);
    expect(provider.challengeById(created.id)?.joined, isFalse);
    expect(await provider.joinChallenge(created), isTrue);
    expect(provider.challengeById(created.id)?.joined, isTrue);

    await provider.loadLeaderboard(created.id);
    expect(provider.leaderboard(created.id).value?.entries.single.isMe, isTrue);

    expect(await provider.deleteChallenge(created), isTrue);
    expect(provider.challengeById(created.id), isNull);
  });

  test('circle 404 (dihapus pemilik) → dihapus dari daftar', () async {
    await provider.load();
    circles.circles.remove(7);

    await provider.loadCircle(7);

    expect(provider.circles, isEmpty);
    expect(provider.detail(7).state, LoadState.error);
  });

  test('gagal memuat → state error dengan pesan', () async {
    circles.error = offlineError;

    await provider.load();

    expect(provider.state, LoadState.error);
    expect(provider.errorMessage, 'Tidak bisa terhubung ke server.');
  });
}
