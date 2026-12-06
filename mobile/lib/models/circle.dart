/// Model Health Circle (respons `/api/circles...`, PRD FR-4.1–4.5).
library;

/// Metrik yang bisa dibagikan ke circle (kolom `user_settings.share_metrics`).
enum SharedMetric {
  score('score', 'Skor Sehat'),
  steps('steps', 'Langkah'),
  water('water', 'Air'),
  sleep('sleep', 'Tidur'),
  mood('mood', 'Mood'),
  medication('medication', 'Status obat');

  const SharedMetric(this.apiValue, this.label);

  final String apiValue;
  final String label;

  static SharedMetric? fromApi(String value) {
    for (final m in values) {
      if (m.apiValue == value) return m;
    }
    return null;
  }

  /// Default PRD: hanya skor & langkah.
  static const defaults = {SharedMetric.score, SharedMetric.steps};
}

/// Peran di circle.
enum CircleRole {
  owner,
  member;

  static CircleRole fromApi(String value) =>
      value == 'owner' ? CircleRole.owner : CircleRole.member;
}

/// Avatar kecil anggota (untuk deretan avatar di daftar circle).
class MemberPreview {
  const MemberPreview({
    required this.userId,
    required this.name,
    this.avatarUrl,
  });

  factory MemberPreview.fromJson(Map<String, dynamic> json) => MemberPreview(
    userId: json['user_id'] as int,
    name: json['name'] as String,
    avatarUrl: json['avatar_url'] as String?,
  );

  final int userId;
  final String name;
  final String? avatarUrl;
}

/// Ringkasan circle (respons `GET /api/circles`).
class CircleSummary {
  const CircleSummary({
    required this.id,
    required this.name,
    required this.icon,
    required this.inviteCode,
    required this.ownerId,
    required this.isOwner,
    required this.memberCount,
    this.preview = const [],
  });

  factory CircleSummary.fromJson(Map<String, dynamic> json) => CircleSummary(
    id: json['id'] as int,
    name: json['name'] as String,
    icon: json['icon'] as String? ?? 'family',
    inviteCode: json['invite_code'] as String,
    ownerId: json['owner_id'] as int,
    isOwner: json['is_owner'] as bool? ?? false,
    memberCount: json['member_count'] as int,
    preview: [
      for (final m in json['members_preview'] as List? ?? const [])
        MemberPreview.fromJson(m as Map<String, dynamic>),
    ],
  );

  /// Ringkasan dari detail (setelah membuat/bergabung).
  factory CircleSummary.fromDetail(CircleDetail d) => CircleSummary(
    id: d.id,
    name: d.name,
    icon: d.icon,
    inviteCode: d.inviteCode,
    ownerId: d.ownerId,
    isOwner: d.isOwner,
    memberCount: d.memberCount,
    preview: [
      for (final m in d.members.take(5))
        MemberPreview(userId: m.userId, name: m.name, avatarUrl: m.avatarUrl),
    ],
  );

  final int id;
  final String name;
  final String icon;
  final String inviteCode;
  final int ownerId;
  final bool isOwner;
  final int memberCount;
  final List<MemberPreview> preview;
}

/// Data hari ini yang DIBAGIKAN anggota (null = tidak dibagikan/belum ada).
class MemberToday {
  const MemberToday({
    this.score,
    this.steps,
    this.waterMl,
    this.sleepMinutes,
    this.mood,
    this.medication,
  });

  factory MemberToday.fromJson(Map<String, dynamic> json) {
    final med = json['medication'] as Map<String, dynamic>?;
    return MemberToday(
      score: json['score'] as int?,
      steps: json['steps'] as int?,
      waterMl: json['water_ml'] as int?,
      sleepMinutes: json['sleep_minutes'] as int?,
      mood: json['mood'] as int?,
      medication: med == null
          ? null
          : (taken: med['taken'] as int, total: med['total'] as int),
    );
  }

  final int? score;
  final int? steps;
  final int? waterMl;
  final int? sleepMinutes;
  final int? mood;
  final ({int taken, int total})? medication;
}

/// Anggota circle beserta data yang ia bagikan.
class CircleMember {
  const CircleMember({
    required this.userId,
    required this.name,
    required this.role,
    required this.isMe,
    required this.shared,
    required this.today,
    this.avatarUrl,
    this.nudgesLeft,
  });

  factory CircleMember.fromJson(Map<String, dynamic> json) => CircleMember(
    userId: json['user_id'] as int,
    name: json['name'] as String,
    avatarUrl: json['avatar_url'] as String?,
    role: CircleRole.fromApi(json['role'] as String),
    isMe: json['is_me'] as bool? ?? false,
    shared: {
      for (final m in json['shared'] as List? ?? const [])
        ?SharedMetric.fromApi(m as String),
    },
    today: MemberToday.fromJson(
      json['today'] as Map<String, dynamic>? ?? const {},
    ),
    nudgesLeft: json['nudges_left'] as int?,
  );

  final int userId;
  final String name;
  final String? avatarUrl;
  final CircleRole role;
  final bool isMe;
  final Set<SharedMetric> shared;
  final MemberToday today;

  /// Sisa colek dari user yang login ke anggota ini hari ini (null = diri sendiri).
  final int? nudgesLeft;

  String get firstName => name.trim().split(' ').first;

  CircleMember copyWith({int? nudgesLeft}) => CircleMember(
    userId: userId,
    name: name,
    avatarUrl: avatarUrl,
    role: role,
    isMe: isMe,
    shared: shared,
    today: today,
    nudgesLeft: nudgesLeft ?? this.nudgesLeft,
  );
}

/// Pendamping → yang didampingi (tabel caregiver_links).
class CaregiverLink {
  const CaregiverLink({
    required this.id,
    required this.caregiverId,
    required this.caregiverName,
    required this.patientId,
    required this.patientName,
  });

  factory CaregiverLink.fromJson(Map<String, dynamic> json) => CaregiverLink(
    id: json['id'] as int,
    caregiverId: json['caregiver_id'] as int,
    caregiverName: json['caregiver_name'] as String,
    patientId: json['patient_id'] as int,
    patientName: json['patient_name'] as String,
  );

  final int id;
  final int caregiverId;
  final String caregiverName;
  final int patientId;
  final String patientName;
}

/// Detail circle (respons `GET /api/circles/{id}`).
class CircleDetail {
  const CircleDetail({
    required this.id,
    required this.name,
    required this.icon,
    required this.inviteCode,
    required this.ownerId,
    required this.isOwner,
    required this.members,
    this.caregivers = const [],
  });

  factory CircleDetail.fromJson(Map<String, dynamic> json) => CircleDetail(
    id: json['id'] as int,
    name: json['name'] as String,
    icon: json['icon'] as String? ?? 'family',
    inviteCode: json['invite_code'] as String,
    ownerId: json['owner_id'] as int,
    isOwner: json['is_owner'] as bool? ?? false,
    members: [
      for (final m in json['members'] as List? ?? const [])
        CircleMember.fromJson(m as Map<String, dynamic>),
    ],
    caregivers: [
      for (final c in json['caregivers'] as List? ?? const [])
        CaregiverLink.fromJson(c as Map<String, dynamic>),
    ],
  );

  final int id;
  final String name;
  final String icon;
  final String inviteCode;
  final int ownerId;
  final bool isOwner;
  final List<CircleMember> members;
  final List<CaregiverLink> caregivers;

  int get memberCount => members.length;

  CircleMember? get me {
    for (final m in members) {
      if (m.isMe) return m;
    }
    return null;
  }

  /// Pendamping yang saya jalankan (saya → orang yang saya dampingi).
  List<CaregiverLink> patientsOf(int caregiverId) => [
    for (final link in caregivers)
      if (link.caregiverId == caregiverId) link,
  ];

  CircleMember? memberById(int userId) {
    for (final m in members) {
      if (m.userId == userId) return m;
    }
    return null;
  }

  CircleDetail copyWith({
    List<CircleMember>? members,
    List<CaregiverLink>? caregivers,
  }) => CircleDetail(
    id: id,
    name: name,
    icon: icon,
    inviteCode: inviteCode,
    ownerId: ownerId,
    isOwner: isOwner,
    members: members ?? this.members,
    caregivers: caregivers ?? this.caregivers,
  );
}

/// Jenis aktivitas feed (kolom `circle_activities.type`).
enum ActivityType {
  circleCreated('circle_created'),
  memberJoined('member_joined'),
  stepsGoal('steps_goal'),
  waterGoal('water_goal'),
  medicationTaken('medication_taken'),
  challengeCreated('challenge_created'),
  challengeJoined('challenge_joined'),
  nudge('nudge'),
  other('');

  const ActivityType(this.apiValue);

  final String apiValue;

  static ActivityType fromApi(String value) =>
      values.firstWhere((t) => t.apiValue == value, orElse: () => other);
}

/// Satu item feed circle (respons `GET /api/circles/{id}/activities`).
class CircleActivity {
  const CircleActivity({
    required this.id,
    required this.type,
    required this.userId,
    required this.userName,
    required this.message,
    required this.createdAt,
    this.avatarUrl,
    this.note,
  });

  factory CircleActivity.fromJson(Map<String, dynamic> json) {
    final user = json['user'] as Map<String, dynamic>;
    return CircleActivity(
      id: json['id'] as int,
      type: ActivityType.fromApi(json['type'] as String),
      userId: user['id'] as int,
      userName: user['name'] as String,
      avatarUrl: user['avatar_url'] as String?,
      message: json['message'] as String,
      note: json['note'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String).toLocal(),
    );
  }

  final int id;
  final ActivityType type;
  final int userId;
  final String userName;
  final String? avatarUrl;

  /// Kalimat dari server, mis. "Dinda mencapai 8.000 langkah hari ini".
  final String message;

  /// Pesan tambahan (mis. isi colek).
  final String? note;
  final DateTime createdAt;
}

/// Satu halaman feed.
class FeedPage {
  const FeedPage({required this.items, this.nextBeforeId});

  factory FeedPage.fromJson(Map<String, dynamic> json) => FeedPage(
    items: [
      for (final a in json['items'] as List)
        CircleActivity.fromJson(a as Map<String, dynamic>),
    ],
    nextBeforeId: json['next_before_id'] as int?,
  );

  final List<CircleActivity> items;

  /// Untuk memuat aktivitas yang lebih lama; null = sudah habis.
  final int? nextBeforeId;
}

/// Colek yang masuk lewat WebSocket (event `NudgeSent`) saat aplikasi
/// terbuka; ditampilkan sebagai toast di layar mana pun (PRD FR-4.4).
class NudgeAlert {
  const NudgeAlert({
    required this.circleId,
    required this.circleName,
    required this.fromUserId,
    required this.fromName,
    this.message,
  });

  factory NudgeAlert.fromJson(Map<String, dynamic> json) {
    final from = json['from'] as Map<String, dynamic>;
    return NudgeAlert(
      circleId: json['circle_id'] as int,
      circleName: json['circle_name'] as String? ?? '',
      fromUserId: from['id'] as int,
      fromName: from['name'] as String,
      message: json['message'] as String?,
    );
  }

  final int circleId;
  final String circleName;
  final int fromUserId;
  final String fromName;

  /// Pesan singkat dari pengirim (boleh kosong).
  final String? message;
}
