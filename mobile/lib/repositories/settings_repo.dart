import '../core/api_client.dart';
import '../models/daily_goals.dart';
import '../models/fasting_mode.dart';

/// Pengaturan milik user di server (tabel `user_settings`) yang juga
/// disimpan di HP: target harian & Mode Puasa.
typedef ServerSettings = ({DailyGoals goals, FastingMode fasting});

/// Repository pengaturan server. Privasi berbagi (`share_metrics`) diatur
/// lewat CircleRepository karena tampil di layar Detail circle.
class SettingsRepository {
  SettingsRepository(this._api);

  final ApiClient _api;

  /// CRUD Read: `GET /api/settings` (target harian + Mode Puasa).
  Future<ServerSettings> fetchSettings() async {
    final json = (await _api.get('/settings'))! as Map<String, dynamic>;
    return (
      goals: DailyGoals.fromJson(json),
      fasting: FastingMode.fromJson(json),
    );
  }

  /// CRUD Update: `PUT /api/settings` — target harian.
  Future<DailyGoals> saveGoals(DailyGoals goals) async {
    final data = await _api.put('/settings', body: goals.toJson());
    return DailyGoals.fromJson(data! as Map<String, dynamic>);
  }

  /// CRUD Update: `PUT /api/settings` — Mode Puasa, agar scheduler N3 di
  /// server memindahkan pengingat minum ke rentang berbuka–sahur.
  Future<FastingMode> saveFasting(FastingMode mode) async {
    final data = await _api.put('/settings', body: mode.toJson());
    return FastingMode.fromJson(data! as Map<String, dynamic>);
  }
}
