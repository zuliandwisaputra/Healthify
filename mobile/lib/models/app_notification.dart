/// Jenis notifikasi (sama dengan App\Enums\NotificationType di server).
enum NotificationKind {
  /// N1 — pengingat minum obat.
  medicationReminder('medication_reminder'),

  /// N2 — obat anggota yang didampingi terlewat.
  medicationMissed('medication_missed'),

  /// N3 — pengingat minum air / Mode Puasa.
  waterReminder('water_reminder'),

  /// N4 — dicolek teman.
  nudge('nudge'),

  /// N5 — disalip di tantangan.
  challengeOvertaken('challenge_overtaken'),

  /// N6 — anggota baru di circle.
  memberJoined('member_joined'),

  /// N6 — tantangan baru.
  challengeCreated('challenge_created'),

  /// Notifikasi uji (php artisan healthify:check-fcm).
  test('test'),
  other('other');

  const NotificationKind(this.apiValue);

  final String apiValue;

  static NotificationKind fromApi(String? value) => values.firstWhere(
    (kind) => kind.apiValue == value,
    orElse: () => NotificationKind.other,
  );
}

/// Satu item Kotak Notifikasi (S15).
class AppNotification {
  const AppNotification({
    required this.id,
    required this.kind,
    required this.title,
    required this.body,
    required this.createdAt,
    this.route,
    this.targetId,
    this.readAt,
  });

  factory AppNotification.fromJson(Map<String, dynamic> json) =>
      AppNotification(
        id: json['id'] as int,
        kind: NotificationKind.fromApi(json['type'] as String?),
        title: json['title'] as String? ?? '',
        body: json['body'] as String? ?? '',
        route: json['route'] as String?,
        targetId: (json['target_id'] as num?)?.toInt(),
        readAt: json['read_at'] == null
            ? null
            : DateTime.parse(json['read_at'] as String).toLocal(),
        createdAt: DateTime.parse(json['created_at'] as String).toLocal(),
      );

  final int id;
  final NotificationKind kind;
  final String title;
  final String body;

  /// Rute go_router yang dibuka saat item diketuk (mis. `/medication`).
  final String? route;
  final int? targetId;
  final DateTime? readAt;
  final DateTime createdAt;

  bool get isRead => readAt != null;

  AppNotification markedRead(DateTime at) => AppNotification(
    id: id,
    kind: kind,
    title: title,
    body: body,
    route: route,
    targetId: targetId,
    readAt: readAt ?? at,
    createdAt: createdAt,
  );
}

/// Satu halaman Kotak Notifikasi + jumlah belum dibaca (badge lonceng).
class NotificationPage {
  const NotificationPage({
    required this.items,
    required this.unreadCount,
    this.nextBeforeId,
  });

  factory NotificationPage.fromJson(Map<String, dynamic> json) =>
      NotificationPage(
        items: [
          for (final item in json['items'] as List<dynamic>? ?? const [])
            AppNotification.fromJson(item as Map<String, dynamic>),
        ],
        unreadCount: (json['unread_count'] as num?)?.toInt() ?? 0,
        nextBeforeId: (json['next_before_id'] as num?)?.toInt(),
      );

  final List<AppNotification> items;
  final int unreadCount;

  /// Untuk memuat halaman berikutnya; null = sudah habis.
  final int? nextBeforeId;
}
