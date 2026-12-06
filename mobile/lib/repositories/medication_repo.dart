import '../core/api_client.dart';
import '../models/medication.dart';

/// Repository obat & dosis (CRUD tabel medications, medication_times,
/// medication_logs lewat Laravel API).
class MedicationRepository {
  MedicationRepository(this._api);

  final ApiClient _api;

  /// CRUD Read: `GET /api/medications`.
  Future<List<Medication>> fetchMedications() async {
    final data = await _api.get('/medications');
    return [
      for (final item in data! as List<dynamic>)
        Medication.fromJson(item as Map<String, dynamic>),
    ];
  }

  /// CRUD Create: `POST /api/medications`.
  Future<Medication> createMedication(MedicationInput input) async {
    final data = await _api.post('/medications', body: input.toJson());
    return Medication.fromJson(data! as Map<String, dynamic>);
  }

  /// CRUD Update: `PUT /api/medications/{id}`.
  Future<Medication> updateMedication(int id, MedicationInput input) async {
    final data = await _api.put('/medications/$id', body: input.toJson());
    return Medication.fromJson(data! as Map<String, dynamic>);
  }

  /// CRUD Delete: `DELETE /api/medications/{id}`.
  Future<void> deleteMedication(int id) => _api.delete('/medications/$id');

  /// CRUD Read: `GET /api/medication-logs/today`.
  Future<List<MedicationDose>> fetchTodayDoses() async {
    final data = await _api.get('/medication-logs/today');
    return [
      for (final item in data! as List<dynamic>)
        MedicationDose.fromJson(item as Map<String, dynamic>),
    ];
  }

  /// CRUD Update: `PATCH /api/medication-logs/{id}` (diminum/dilewati/batal).
  Future<MedicationDose> updateDose(int id, DoseStatus status) async {
    final data = await _api.patch(
      '/medication-logs/$id',
      body: {'status': status.apiValue},
    );
    return MedicationDose.fromJson(data! as Map<String, dynamic>);
  }
}
