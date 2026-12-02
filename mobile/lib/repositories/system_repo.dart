import '../core/api_client.dart';
import '../models/server_status.dart';

/// Repository untuk endpoint sistem (cek koneksi server).
class SystemRepository {
  SystemRepository(this._api);

  final ApiClient _api;

  /// Alamat API yang sedang dipakai, ditampilkan di layar cek koneksi.
  String get baseUrl => _api.baseUrl;

  /// `GET /api/ping`: memastikan Laravel bisa dijangkau dari HP/emulator.
  Future<ServerStatus> ping() async {
    final data = await _api.get('/ping');
    return ServerStatus.fromJson(data! as Map<String, dynamic>);
  }
}
