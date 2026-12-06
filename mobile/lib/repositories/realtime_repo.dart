import '../core/api_client.dart';
import '../core/realtime_service.dart';

/// Repository WebSocket: pengaturan Reverb dari server.
class RealtimeRepository {
  RealtimeRepository(this._api);

  final ApiClient _api;

  /// `GET /api/realtime/config`: kunci publik & port Reverb (perlu login).
  Future<RealtimeConfig> fetchConfig() async {
    final data = await _api.get('/realtime/config');
    return RealtimeConfig.fromJson(data! as Map<String, dynamic>);
  }
}
