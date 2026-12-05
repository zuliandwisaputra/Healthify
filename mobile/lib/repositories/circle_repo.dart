import '../core/api_client.dart';
import '../models/challenge.dart';
import '../models/circle.dart';

/// Repository Health Circle (CRUD tabel circles, circle_members,
/// caregiver_links, circle_activities, nudges lewat Laravel API).
class CircleRepository {
  CircleRepository(this._api);

  final ApiClient _api;

  /// CRUD Read: `GET /api/circles` — circle yang saya ikuti.
  Future<List<CircleSummary>> fetchCircles() async {
    final data = await _api.get('/circles');
    return [
      for (final item in data! as List<dynamic>)
        CircleSummary.fromJson(item as Map<String, dynamic>),
    ];
  }

  /// CRUD Read: `GET /api/circles/{id}` — anggota + data yang dibagikan.
  Future<CircleDetail> fetchCircle(int id) async {
    final data = await _api.get('/circles/$id');
    return CircleDetail.fromJson(data! as Map<String, dynamic>);
  }

  /// CRUD Create: `POST /api/circles` — kode undangan dibuat server.
  Future<CircleDetail> createCircle({
    required String name,
    required String icon,
  }) async {
    final data = await _api.post(
      '/circles',
      body: {'name': name.trim(), 'icon': icon},
    );
    return CircleDetail.fromJson(data! as Map<String, dynamic>);
  }

  /// CRUD Update: `PUT /api/circles/{id}` (nama, ikon, atau kode baru).
  Future<CircleDetail> updateCircle(
    int id, {
    String? name,
    String? icon,
    bool regenerateCode = false,
  }) async {
    final data = await _api.put(
      '/circles/$id',
      body: {
        'name': ?name?.trim(),
        'icon': ?icon,
        if (regenerateCode) 'regenerate_code': true,
      },
    );
    return CircleDetail.fromJson(data! as Map<String, dynamic>);
  }

  /// CRUD Delete: `DELETE /api/circles/{id}` (khusus pemilik).
  Future<void> deleteCircle(int id) => _api.delete('/circles/$id');

  /// CRUD Create: `POST /api/circles/join` — gabung dengan kode 6 karakter.
  Future<CircleDetail> joinCircle(String inviteCode) async {
    final data = await _api.post(
      '/circles/join',
      body: {'invite_code': inviteCode.trim()},
    );
    return CircleDetail.fromJson(data! as Map<String, dynamic>);
  }

  /// CRUD Delete: `DELETE /api/circles/{id}/members/{userId}`
  /// (keluar sendiri, atau pemilik mengeluarkan anggota).
  Future<void> removeMember(int circleId, int userId) =>
      _api.delete('/circles/$circleId/members/$userId');

  /// CRUD Create: `POST /api/circles/{id}/caregivers` — tetapkan pendamping.
  Future<CircleDetail> assignCaregiver(
    int circleId, {
    required int caregiverId,
    required int patientId,
  }) async {
    final data = await _api.post(
      '/circles/$circleId/caregivers',
      body: {'caregiver_id': caregiverId, 'patient_id': patientId},
    );
    return CircleDetail.fromJson(data! as Map<String, dynamic>);
  }

  /// CRUD Delete: `DELETE /api/caregivers/{id}` — cabut pendamping.
  Future<void> removeCaregiver(int linkId) =>
      _api.delete('/caregivers/$linkId');

  /// CRUD Read: `GET /api/caregiver/patients/{id}/today` (layar S12).
  Future<PatientToday> fetchPatientToday(int patientId) async {
    final data = await _api.get('/caregiver/patients/$patientId/today');
    return PatientToday.fromJson(data! as Map<String, dynamic>);
  }

  /// CRUD Read: `GET /api/circles/{id}/activities` (feed, terbaru dulu).
  Future<FeedPage> fetchActivities(int circleId, {int? beforeId}) async {
    final data = await _api.get(
      '/circles/$circleId/activities',
      query: {'before_id': ?beforeId},
    );
    return FeedPage.fromJson(data! as Map<String, dynamic>);
  }

  /// CRUD Create: `POST /api/circles/{id}/nudges` — colek anggota.
  /// Mengembalikan sisa colek ke anggota itu hari ini.
  Future<int> nudge(int circleId, int toUserId, {String? message}) async {
    final data = await _api.post(
      '/circles/$circleId/nudges',
      body: {'to_user_id': toUserId, 'message': ?message},
    );
    return (data! as Map<String, dynamic>)['nudges_left'] as int;
  }

  /// CRUD Read: metrik yang saya bagikan (`GET /api/settings`).
  Future<Set<SharedMetric>> fetchSharedMetrics() async {
    final data = await _api.get('/settings');
    return _metrics((data! as Map<String, dynamic>)['share_metrics']);
  }

  /// CRUD Update: ubah privasi berbagi (`PUT /api/settings`).
  Future<Set<SharedMetric>> saveSharedMetrics(Set<SharedMetric> metrics) async {
    final data = await _api.put(
      '/settings',
      body: {
        'share_metrics': [
          for (final m in SharedMetric.values)
            if (metrics.contains(m)) m.apiValue,
        ],
      },
    );
    return _metrics((data! as Map<String, dynamic>)['share_metrics']);
  }

  Set<SharedMetric> _metrics(Object? raw) => {
    for (final m in raw as List? ?? const []) ?SharedMetric.fromApi('$m'),
  };
}
