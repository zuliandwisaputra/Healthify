import '../core/date_utils.dart';
import 'medication.dart';

/// Jenis tantangan (PRD FR-5.1).
enum ChallengeMetric {
  steps('steps', 'Langkah', 'langkah', 8000, 1000, 50000, 500),
  water('water', 'Minum air', 'ml', 2000, 500, 5000, 250);

  const ChallengeMetric(
    this.apiValue,
    this.label,
    this.unit,
    this.defaultTarget,
    this.minTarget,
    this.maxTarget,
    this.step,
  );

  final String apiValue;
  final String label;
  final String unit;
  final int defaultTarget;
  final int minTarget;
  final int maxTarget;

  /// Kelipatan tombol +/− di form.
  final int step;

  static ChallengeMetric fromApi(String value) =>
      value == 'water' ? ChallengeMetric.water : ChallengeMetric.steps;
}

enum ChallengeStatus {
  upcoming('Akan datang'),
  active('Berjalan'),
  finished('Selesai');

  const ChallengeStatus(this.label);

  final String label;

  static ChallengeStatus fromApi(String value) => switch (value) {
    'upcoming' => ChallengeStatus.upcoming,
    'finished' => ChallengeStatus.finished,
    _ => ChallengeStatus.active,
  };
}

/// Tantangan bareng (respons `/api/challenges...`).
class Challenge {
  const Challenge({
    required this.id,
    required this.circleId,
    required this.circleName,
    required this.creatorId,
    required this.creatorName,
    required this.title,
    required this.metric,
    required this.dailyTarget,
    required this.startDate,
    required this.endDate,
    required this.durationDays,
    required this.currentDay,
    required this.status,
    required this.participantCount,
    required this.joined,
    this.myProgress,
    this.canEdit = false,
    this.canDelete = false,
  });

  factory Challenge.fromJson(Map<String, dynamic> json) => Challenge(
    id: json['id'] as int,
    circleId: json['circle_id'] as int,
    circleName: json['circle_name'] as String? ?? '',
    creatorId: json['creator_id'] as int,
    creatorName: json['creator_name'] as String? ?? '',
    title: json['title'] as String,
    metric: ChallengeMetric.fromApi(json['metric'] as String),
    dailyTarget: json['daily_target'] as int,
    startDate: parseApiDate(json['start_date'] as String),
    endDate: parseApiDate(json['end_date'] as String),
    durationDays: json['duration_days'] as int,
    currentDay: json['current_day'] as int,
    status: ChallengeStatus.fromApi(json['status'] as String),
    participantCount: json['participant_count'] as int,
    joined: json['joined'] as bool? ?? false,
    myProgress: json['my_progress'] as int?,
    canEdit: json['can_edit'] as bool? ?? false,
    canDelete: json['can_delete'] as bool? ?? false,
  );

  final int id;
  final int circleId;
  final String circleName;
  final int creatorId;
  final String creatorName;
  final String title;
  final ChallengeMetric metric;
  final int dailyTarget;
  final DateTime startDate;
  final DateTime endDate;
  final int durationDays;

  /// Hari ke berapa (0 = belum mulai).
  final int currentDay;
  final ChallengeStatus status;
  final int participantCount;
  final bool joined;
  final int? myProgress;
  final bool canEdit;
  final bool canDelete;

  /// Target total selama tantangan (target harian × durasi).
  int get totalTarget => dailyTarget * durationDays;
}

/// Data form buat/ubah tantangan (body `POST`/`PUT /api/challenges`).
class ChallengeInput {
  const ChallengeInput({
    required this.circleId,
    required this.title,
    required this.metric,
    required this.dailyTarget,
    required this.startDate,
    required this.durationDays,
  });

  final int circleId;
  final String title;
  final ChallengeMetric metric;
  final int dailyTarget;
  final DateTime startDate;
  final int durationDays;

  DateTime get endDate =>
      dateOnly(startDate).add(Duration(days: durationDays - 1));

  /// [includeCircle] false untuk `PUT` (circle tidak bisa dipindah).
  Map<String, dynamic> toJson({bool includeCircle = true}) => {
    if (includeCircle) 'circle_id': circleId,
    'title': title.trim(),
    'metric': metric.apiValue,
    'daily_target': dailyTarget,
    'start_date': apiDate(startDate),
    'end_date': apiDate(endDate),
  };
}

/// Satu baris leaderboard.
class LeaderboardEntry {
  const LeaderboardEntry({
    required this.rank,
    required this.userId,
    required this.name,
    required this.totalProgress,
    required this.daysMet,
    required this.isMe,
    this.avatarUrl,
  });

  factory LeaderboardEntry.fromJson(Map<String, dynamic> json) =>
      LeaderboardEntry(
        rank: json['rank'] as int,
        userId: json['user_id'] as int,
        name: json['name'] as String,
        avatarUrl: json['avatar_url'] as String?,
        totalProgress: json['total_progress'] as int,
        daysMet: json['days_met'] as int,
        isMe: json['is_me'] as bool? ?? false,
      );

  final int rank;
  final int userId;
  final String name;
  final String? avatarUrl;
  final int totalProgress;

  /// Jumlah hari target harian tercapai.
  final int daysMet;
  final bool isMe;
}

/// Respons `GET /api/challenges/{id}/leaderboard`.
class Leaderboard {
  const Leaderboard({required this.challenge, required this.entries});

  factory Leaderboard.fromJson(Map<String, dynamic> json) => Leaderboard(
    challenge: Challenge.fromJson(json['challenge'] as Map<String, dynamic>),
    entries: [
      for (final e in json['entries'] as List)
        LeaderboardEntry.fromJson(e as Map<String, dynamic>),
    ],
  );

  final Challenge challenge;
  final List<LeaderboardEntry> entries;
}

/// Status obat hari ini milik orang yang didampingi
/// (respons `GET /api/caregiver/patients/{id}/today`, layar S12).
class PatientToday {
  const PatientToday({
    required this.patientId,
    required this.name,
    required this.doses,
    this.avatarUrl,
  });

  factory PatientToday.fromJson(Map<String, dynamic> json) {
    final patient = json['patient'] as Map<String, dynamic>;
    return PatientToday(
      patientId: patient['id'] as int,
      name: patient['name'] as String,
      avatarUrl: patient['avatar_url'] as String?,
      doses: [
        for (final d in json['doses'] as List)
          MedicationDose.fromJson(d as Map<String, dynamic>),
      ],
    );
  }

  final int patientId;
  final String name;
  final String? avatarUrl;
  final List<MedicationDose> doses;

  PatientToday copyWith({List<MedicationDose>? doses}) => PatientToday(
    patientId: patientId,
    name: name,
    avatarUrl: avatarUrl,
    doses: doses ?? this.doses,
  );

  int get taken => doses.where((d) => d.status == DoseStatus.taken).length;
}
