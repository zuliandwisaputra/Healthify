import 'package:flutter_test/flutter_test.dart';
import 'package:healthify/models/challenge.dart';
import 'package:healthify/models/circle.dart';

/// Bentuk JSON mengikuti respons Laravel (CircleOverview, CircleResource,
/// CircleActivityResource, ChallengeResource, ChallengeProgress).
void main() {
  test('CircleDetail.fromJson: metrik tidak dibagikan = null', () {
    final detail = CircleDetail.fromJson({
      'id': 7,
      'name': 'Keluarga',
      'icon': 'family',
      'invite_code': 'K7Q2MX',
      'owner_id': 1,
      'my_role': 'owner',
      'is_owner': true,
      'member_count': 2,
      'members': [
        {
          'user_id': 1,
          'name': 'Sari Wulandari',
          'avatar_url': null,
          'role': 'owner',
          'joined_at': '2026-12-01T08:00:00+07:00',
          'is_me': true,
          'shared': ['score', 'steps'],
          'today': {
            'score': 72,
            'steps': 5400,
            'water_ml': null,
            'sleep_minutes': null,
            'mood': null,
            'medication': null,
          },
          'nudges_left': null,
        },
        {
          'user_id': 2,
          'name': 'Budi',
          'avatar_url': 'https://example.com/a.png',
          'role': 'member',
          'joined_at': '2026-12-02T08:00:00+07:00',
          'is_me': false,
          'shared': ['medication', 'unknown'],
          'today': {
            'score': null,
            'steps': null,
            'water_ml': null,
            'sleep_minutes': null,
            'mood': null,
            'medication': {'taken': 1, 'total': 2},
          },
          'nudges_left': 3,
        },
      ],
      'caregivers': [
        {
          'id': 5,
          'caregiver_id': 1,
          'caregiver_name': 'Sari Wulandari',
          'patient_id': 2,
          'patient_name': 'Budi',
        },
      ],
    });

    expect(detail.me?.name, 'Sari Wulandari');
    expect(detail.me?.role, CircleRole.owner);
    final budi = detail.memberById(2)!;
    expect(budi.shared, {SharedMetric.medication});
    expect(budi.today.steps, isNull);
    expect(budi.today.medication, (taken: 1, total: 2));
    expect(budi.nudgesLeft, 3);
    expect(detail.patientsOf(1).single.patientName, 'Budi');
  });

  test('CircleSummary & feed', () {
    final summary = CircleSummary.fromJson({
      'id': 7,
      'name': 'Keluarga',
      'icon': 'family',
      'invite_code': 'K7Q2MX',
      'owner_id': 1,
      'is_owner': false,
      'member_count': 3,
      'members_preview': [
        {'user_id': 1, 'name': 'Sari', 'avatar_url': null},
      ],
    });
    expect(summary.memberCount, 3);
    expect(summary.preview.single.name, 'Sari');

    final page = FeedPage.fromJson({
      'items': [
        {
          'id': 9,
          'circle_id': 7,
          'type': 'nudge',
          'user': {'id': 2, 'name': 'Budi', 'avatar_url': null},
          'message': 'Budi mencolek Sari',
          'note': 'Ayo jalan!',
          'payload': {'to_user_id': 1, 'message': 'Ayo jalan!'},
          'created_at': '2026-12-05T09:30:00+07:00',
        },
      ],
      'next_before_id': null,
    });
    expect(page.items.single.type, ActivityType.nudge);
    expect(page.items.single.note, 'Ayo jalan!');
    expect(page.nextBeforeId, isNull);
  });

  test('Challenge & leaderboard', () {
    final board = Leaderboard.fromJson({
      'challenge': {
        'id': 30,
        'circle_id': 7,
        'circle_name': 'Keluarga',
        'creator_id': 1,
        'creator_name': 'Sari',
        'title': '7 hari 8.000 langkah',
        'metric': 'steps',
        'daily_target': 8000,
        'start_date': '2026-12-03',
        'end_date': '2026-12-09',
        'duration_days': 7,
        'current_day': 3,
        'status': 'active',
        'participant_count': 2,
        'joined': true,
        'my_progress': 21400,
        'can_edit': false,
        'can_delete': true,
      },
      'entries': [
        {
          'rank': 1,
          'user_id': 2,
          'name': 'Budi',
          'avatar_url': null,
          'total_progress': 25000,
          'days_met': 3,
          'is_me': false,
        },
      ],
    });
    expect(board.challenge.status, ChallengeStatus.active);
    expect(board.challenge.startDate, DateTime(2026, 12, 3));
    expect(board.challenge.totalTarget, 56000);
    expect(board.entries.single.daysMet, 3);
  });

  test('ChallengeInput.toJson: tanggal selesai dari durasi', () {
    final input = ChallengeInput(
      circleId: 7,
      title: '  Minum air  ',
      metric: ChallengeMetric.water,
      dailyTarget: 2000,
      startDate: DateTime(2026, 12, 30),
      durationDays: 7,
    );
    expect(input.toJson(), {
      'circle_id': 7,
      'title': 'Minum air',
      'metric': 'water',
      'daily_target': 2000,
      'start_date': '2026-12-30',
      'end_date': '2027-01-05',
    });
    expect(
      input.toJson(includeCircle: false).containsKey('circle_id'),
      isFalse,
    );
  });
}
