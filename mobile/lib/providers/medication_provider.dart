import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/api_client.dart';
import '../core/load_state.dart';
import '../models/medication.dart';
import '../repositories/medication_repo.dart';
import 'auth_provider.dart';

/// Provider (ChangeNotifier) #4 — daftar obat, dosis hari ini, dan tandai
/// diminum/dilewati. Status pendamping realtime menyusul di Fase 5.
class MedicationProvider extends ChangeNotifier {
  MedicationProvider({required this._repository, this._clock = DateTime.now});

  final MedicationRepository _repository;
  final DateTime Function() _clock;

  List<Medication> _medications = const [];
  List<MedicationDose> _doses = const [];
  LoadState _state = LoadState.idle;
  String? _errorMessage;
  bool _busy = false;
  int? _userId;
  bool _disposed = false;

  List<Medication> get medications => _medications;
  List<MedicationDose> get todayDoses => _doses;
  LoadState get state => _state;
  String? get errorMessage => _errorMessage;
  bool get isBusy => _busy;

  /// Kepatuhan obat hari ini untuk Skor Sehat: dosis diminum / total dosis.
  ({int taken, int total}) get adherence => (
    taken: _doses.where((d) => d.status == DoseStatus.taken).length,
    total: _doses.length,
  );

  /// Dosis berikutnya yang belum ditandai (untuk kartu di Beranda).
  MedicationDose? get nextDose {
    for (final dose in _doses) {
      if (dose.status == DoseStatus.pending) return dose;
    }
    return null;
  }

  /// Dosis belum ditandai yang jadwalnya sudah lewat.
  bool isOverdue(MedicationDose dose) =>
      dose.status == DoseStatus.pending && dose.scheduledAt.isBefore(_clock());

  /// Dipanggil ChangeNotifierProxyProvider saat user login/logout.
  void updateAuth(AuthProvider auth) {
    final userId = auth.isAuthenticated ? auth.user?.id : null;
    if (userId == _userId) return;
    _userId = userId;
    if (userId == null) {
      _medications = const [];
      _doses = const [];
      _state = LoadState.idle;
      _notifyLater();
    } else {
      scheduleMicrotask(load);
    }
  }

  /// CRUD Read: muat daftar obat & dosis hari ini sekaligus.
  Future<void> load() async {
    _state = LoadState.loading;
    _errorMessage = null;
    _notify();
    try {
      final results = await Future.wait([
        _repository.fetchMedications(),
        _repository.fetchTodayDoses(),
      ]);
      _medications = results[0] as List<Medication>;
      _doses = results[1] as List<MedicationDose>;
      _state = LoadState.ready;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      _state = LoadState.error;
    }
    _notify();
  }

  /// CRUD Update: tandai dosis. Tampilan langsung berubah (optimistis),
  /// lalu dikembalikan jika server gagal.
  Future<bool> markDose(MedicationDose dose, DoseStatus status) async {
    final index = _doses.indexWhere((d) => d.id == dose.id);
    if (index < 0) return false;
    final previous = _doses[index];
    _replaceDose(previous.copyWith(status: status, takenAt: _clock()));
    _errorMessage = null;
    _notify();
    try {
      _replaceDose(await _repository.updateDose(dose.id, status));
      _notify();
      return true;
    } on ApiException catch (e) {
      _replaceDose(previous);
      _errorMessage = e.message;
      _notify();
      return false;
    }
  }

  /// CRUD Create.
  Future<bool> createMedication(MedicationInput input) =>
      _mutate(() => _repository.createMedication(input));

  /// CRUD Update.
  Future<bool> updateMedication(int id, MedicationInput input) =>
      _mutate(() => _repository.updateMedication(id, input));

  /// CRUD Delete.
  Future<bool> deleteMedication(int id) =>
      _mutate(() => _repository.deleteMedication(id));

  Medication? medicationById(int id) {
    for (final m in _medications) {
      if (m.id == id) return m;
    }
    return null;
  }

  void clearError() {
    _errorMessage = null;
    _notify();
  }

  /// Simpan perubahan obat lalu muat ulang (jadwal dosis hari ini ikut berubah).
  Future<bool> _mutate(Future<Object?> Function() action) async {
    if (_busy) return false;
    _busy = true;
    _errorMessage = null;
    _notify();
    try {
      await action();
      final results = await Future.wait([
        _repository.fetchMedications(),
        _repository.fetchTodayDoses(),
      ]);
      _medications = results[0] as List<Medication>;
      _doses = results[1] as List<MedicationDose>;
      _state = LoadState.ready;
      return true;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      return false;
    } finally {
      _busy = false;
      _notify();
    }
  }

  void _replaceDose(MedicationDose dose) {
    _doses = [
      for (final d in _doses)
        if (d.id == dose.id) dose else d,
    ];
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  void _notifyLater() => scheduleMicrotask(_notify);

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
