import '../core/api_client.dart';
import '../core/prefs_service.dart';
import '../models/emergency_card.dart';

/// Hasil memuat Kartu Darurat: dari server, atau dari cache saat offline.
class EmergencyCardResult {
  const EmergencyCardResult({required this.card, required this.fromCache});

  final EmergencyCard? card;

  /// `true` jika server tidak bisa dihubungi dan data diambil dari cache.
  final bool fromCache;
}

/// Repository Kartu Darurat: CRUD lewat API + cache SharedPreferences
/// agar kartu tetap bisa dibuka tanpa internet (PRD FR-8.2).
class EmergencyRepository {
  EmergencyRepository(this._api, this._prefs);

  final ApiClient _api;
  final PrefsService _prefs;

  /// Salinan terakhir di HP (bisa dibuka tanpa internet).
  EmergencyCard? get cached => _prefs.emergencyCardCache;

  /// CRUD Read: ambil dari server lalu perbarui cache; jika gagal karena
  /// offline/server mati, kembalikan salinan dari SharedPreferences.
  Future<EmergencyCardResult> fetch() async {
    try {
      final data = await _api.get('/emergency-card');
      if (data == null) {
        await _prefs.clearEmergencyCardCache();
        return const EmergencyCardResult(card: null, fromCache: false);
      }
      final card = EmergencyCard.fromJson(data as Map<String, dynamic>);
      await _prefs.saveEmergencyCardCache(card);
      return EmergencyCardResult(card: card, fromCache: false);
    } on ApiException catch (e) {
      final cache = _prefs.emergencyCardCache;
      if (cache == null || e.statusCode != null) rethrow;
      return EmergencyCardResult(card: cache, fromCache: true);
    }
  }

  /// CRUD Create/Update: `PUT /api/emergency-card`, lalu simpan cache.
  Future<EmergencyCard> save(EmergencyCard card) async {
    final data = await _api.put('/emergency-card', body: card.toRequestJson());
    final saved = EmergencyCard.fromJson(data! as Map<String, dynamic>);
    await _prefs.saveEmergencyCardCache(saved);
    return saved;
  }

  /// CRUD Delete: `DELETE /api/emergency-card`, lalu hapus cache.
  Future<void> delete() async {
    await _api.delete('/emergency-card');
    await _prefs.clearEmergencyCardCache();
  }
}
