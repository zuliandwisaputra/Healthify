import '../core/api_client.dart';
import '../models/challenge.dart';

/// Repository tantangan bareng (CRUD tabel challenges &
/// challenge_participants lewat Laravel API).
class ChallengeRepository {
  ChallengeRepository(this._api);

  final ApiClient _api;

  /// CRUD Read: `GET /api/circles/{id}/challenges`.
  Future<List<Challenge>> fetchChallenges(int circleId) async {
    final data = await _api.get('/circles/$circleId/challenges');
    return [
      for (final item in data! as List<dynamic>)
        Challenge.fromJson(item as Map<String, dynamic>),
    ];
  }

  /// CRUD Create: `POST /api/challenges` — pembuat otomatis ikut.
  Future<Challenge> createChallenge(ChallengeInput input) async {
    final data = await _api.post('/challenges', body: input.toJson());
    return Challenge.fromJson(data! as Map<String, dynamic>);
  }

  /// CRUD Update: `PUT /api/challenges/{id}` (sebelum tantangan dimulai).
  Future<Challenge> updateChallenge(int id, ChallengeInput input) async {
    final data = await _api.put(
      '/challenges/$id',
      body: input.toJson(includeCircle: false),
    );
    return Challenge.fromJson(data! as Map<String, dynamic>);
  }

  /// CRUD Delete: `DELETE /api/challenges/{id}`.
  Future<void> deleteChallenge(int id) => _api.delete('/challenges/$id');

  /// CRUD Create: `POST /api/challenges/{id}/join` — ikut tantangan.
  Future<Challenge> joinChallenge(int id) async {
    final data = await _api.post('/challenges/$id/join');
    return Challenge.fromJson(data! as Map<String, dynamic>);
  }

  /// CRUD Delete: `DELETE /api/challenges/{id}/leave` — keluar tantangan.
  Future<Challenge> leaveChallenge(int id) async {
    final data = await _api.delete('/challenges/$id/leave');
    return Challenge.fromJson(data! as Map<String, dynamic>);
  }

  /// CRUD Read: `GET /api/challenges/{id}/leaderboard`.
  Future<Leaderboard> fetchLeaderboard(int id) async {
    final data = await _api.get('/challenges/$id/leaderboard');
    return Leaderboard.fromJson(data! as Map<String, dynamic>);
  }
}
