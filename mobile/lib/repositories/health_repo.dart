import '../core/api_client.dart';
import '../core/date_utils.dart';
import '../models/daily_log.dart';

/// Repository catatan harian, air, dan langkah (CRUD tabel daily_logs &
/// water_entries lewat Laravel API).
class HealthRepository {
  HealthRepository(this._api);

  final ApiClient _api;

  /// CRUD Read: `GET /api/daily-logs?from=&to=` (terbaru dulu).
  Future<List<DailyLog>> fetchLogs({
    required DateTime from,
    required DateTime to,
  }) async {
    final data = await _api.get(
      '/daily-logs',
      query: {'from': apiDate(from), 'to': apiDate(to)},
    );
    return [
      for (final item in data! as List<dynamic>)
        DailyLog.fromJson(item as Map<String, dynamic>),
    ];
  }

  /// CRUD Read: `GET /api/daily-logs/{date}` beserta daftar input air.
  Future<DailyLog> fetchLog(DateTime date) async {
    final data = await _api.get('/daily-logs/${apiDate(date)}');
    return DailyLog.fromJson(data! as Map<String, dynamic>);
  }

  /// CRUD Create/Update: `PUT /api/daily-logs/{date}` (upsert per tanggal).
  /// [fields] hanya berisi kolom yang diubah, mis. `{'mood': 4}`.
  Future<DailyLog> saveLog(DateTime date, Map<String, Object?> fields) async {
    final data = await _api.put('/daily-logs/${apiDate(date)}', body: fields);
    return DailyLog.fromJson(data! as Map<String, dynamic>);
  }

  /// CRUD Delete: `DELETE /api/daily-logs/{date}`.
  Future<void> deleteLog(DateTime date) =>
      _api.delete('/daily-logs/${apiDate(date)}');

  /// CRUD Create: `POST /api/water-entries`. Mengembalikan total air hari itu.
  Future<({WaterEntry entry, int totalMl})> addWater(
    DateTime date,
    int amountMl,
  ) async {
    final data = await _api.post(
      '/water-entries',
      body: {'amount_ml': amountMl, 'log_date': apiDate(date)},
    ) as Map<String, dynamic>;
    return (
      entry: WaterEntry.fromJson(data['entry'] as Map<String, dynamic>),
      totalMl: data['water_ml'] as int,
    );
  }

  /// CRUD Delete: `DELETE /api/water-entries/{id}`. Mengembalikan total baru.
  Future<int> deleteWater(int entryId) async {
    final data =
        await _api.delete('/water-entries/$entryId') as Map<String, dynamic>;
    return data['water_ml'] as int;
  }

  /// `POST /api/steps/sync`: kirim tambahan langkah dari sensor.
  Future<DailyLog> syncSteps(DateTime date, int delta) async {
    final data = await _api.post(
      '/steps/sync',
      body: {'steps_delta': delta, 'log_date': apiDate(date)},
    );
    return DailyLog.fromJson(data! as Map<String, dynamic>);
  }
}
