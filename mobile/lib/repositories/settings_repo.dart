import '../core/api_client.dart';
import '../models/daily_goals.dart';

/// Repository pengaturan server (tabel user_settings).
/// Fase 2 memakai bagian target harian; Mode Puasa & privasi menyusul.
class SettingsRepository {
  SettingsRepository(this._api);

  final ApiClient _api;

  /// CRUD Read: `GET /api/settings`.
  Future<DailyGoals> fetchGoals() async {
    final data = await _api.get('/settings');
    return DailyGoals.fromJson(data! as Map<String, dynamic>);
  }

  /// CRUD Update: `PUT /api/settings`.
  Future<DailyGoals> saveGoals(DailyGoals goals) async {
    final data = await _api.put('/settings', body: goals.toJson());
    return DailyGoals.fromJson(data! as Map<String, dynamic>);
  }
}
