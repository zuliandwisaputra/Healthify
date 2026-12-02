import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healthify/core/api_client.dart';
import 'package:healthify/core/date_utils.dart';
import 'package:healthify/core/permission_service.dart';
import 'package:healthify/core/prefs_service.dart';
import 'package:healthify/core/step_counter.dart';
import 'package:healthify/models/app_user.dart';
import 'package:healthify/models/daily_goals.dart';
import 'package:healthify/models/daily_log.dart';
import 'package:healthify/models/emergency_card.dart';
import 'package:healthify/models/medication.dart';
import 'package:healthify/repositories/auth_repo.dart';
import 'package:healthify/repositories/emergency_repo.dart';
import 'package:healthify/repositories/health_repo.dart';
import 'package:healthify/repositories/medication_repo.dart';
import 'package:healthify/repositories/settings_repo.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

/// Ukuran layar HP (Pixel: 411 x 914 dp), bukan 800 x 600 bawaan tes.
void usePhoneScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.625;
  addTearDown(tester.view.reset);
}

/// PrefsService di atas SharedPreferences versi memori (tanpa HP/emulator).
Future<PrefsService> createTestPrefs([Map<String, Object> data = const {}]) {
  SharedPreferencesAsyncPlatform.instance =
      InMemorySharedPreferencesAsync.withData(Map.of(data));
  return PrefsService.create();
}

AppUser testUser({
  int id = 1,
  String name = 'Sari Wulandari',
  bool profileCompleted = false,
  DateTime? birthDate,
  int? heightCm,
  Gender? gender,
  double? initialWeightKg,
}) => AppUser(
  id: id,
  name: name,
  email: 'sari@example.com',
  birthDate: birthDate,
  heightCm: heightCm,
  gender: gender,
  profileCompleted: profileCompleted,
  initialWeightKg: initialWeightKg,
);

/// AuthRepository palsu: tidak menghubungi Google, Firebase, maupun server.
class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({AuthSession? session, AppUser? me})
    : session =
          session ??
          AuthSession(token: 'token-baru', user: testUser(), isNewUser: true),
      me = me ?? testUser(profileCompleted: true);

  AuthSession session;
  AppUser me;

  /// Jika diisi, signInWithGoogle melempar exception ini.
  Exception? signInError;
  Exception? fetchMeError;

  String? currentToken;
  void Function()? unauthorizedCallback;
  int signInCalls = 0;
  int signOutCalls = 0;
  Map<String, Object?>? lastProfileUpdate;

  @override
  set token(String? value) => currentToken = value;

  @override
  set onUnauthorized(void Function()? callback) =>
      unauthorizedCallback = callback;

  @override
  Future<AuthSession> signInWithGoogle() async {
    signInCalls++;
    if (signInError != null) throw signInError!;
    return session;
  }

  @override
  Future<AppUser> fetchMe() async {
    if (fetchMeError != null) throw fetchMeError!;
    return me;
  }

  @override
  Future<AppUser> updateProfile({
    String? name,
    DateTime? birthDate,
    Gender? gender,
    int? heightCm,
  }) async {
    lastProfileUpdate = {
      'birth_date': birthDate,
      'gender': gender,
      'height_cm': heightCm,
    };
    return AppUser(
      id: me.id,
      name: name ?? me.name,
      email: me.email,
      birthDate: birthDate,
      gender: gender,
      heightCm: heightCm,
      profileCompleted: birthDate != null && heightCm != null,
    );
  }

  @override
  Future<void> signOut() async {
    signOutCalls++;
    currentToken = null;
  }

  /// Simulasi server membalas 401.
  void simulateUnauthorized() => unauthorizedCallback?.call();
}

/// PermissionService palsu: izin dikendalikan dari tes.
class FakePermissionService implements PermissionService {
  final Map<AppPermission, bool> granted = {
    for (final p in AppPermission.values) p: false,
  };
  final List<AppPermission> requested = [];

  @override
  Future<bool> isGranted(AppPermission permission) async =>
      granted[permission]!;

  @override
  Future<bool> request(AppPermission permission) async {
    requested.add(permission);
    return granted[permission] = true;
  }

  @override
  Future<bool> openSettings() async => true;
}

/// Error API umum untuk tes.
const offlineError = ApiException('Tidak bisa terhubung ke server.');
const unauthorizedError = ApiException('Sesi berakhir.', statusCode: 401);

// ---------------------------------------------------------------- Fase 2

/// HealthRepository palsu berbasis memori.
class FakeHealthRepository implements HealthRepository {
  final Map<String, DailyLog> logs = {};
  final List<({DateTime date, int delta})> stepSyncs = [];
  final List<Map<String, Object?>> savedFields = [];
  int _nextWaterId = 1;
  Exception? error;

  String _key(DateTime d) => apiDate(d);

  DailyLog _get(DateTime d) => logs[_key(d)] ?? DailyLog.empty(d);

  @override
  Future<DailyLog> fetchLog(DateTime date) async {
    if (error != null) throw error!;
    return _get(date);
  }

  @override
  Future<List<DailyLog>> fetchLogs({
    required DateTime from,
    required DateTime to,
  }) async {
    if (error != null) throw error!;
    final list =
        logs.values
            .where(
              (l) => !l.date.isBefore(dateOnly(from)) && !l.date.isAfter(to),
            )
            .toList()
          ..sort((a, b) => b.date.compareTo(a.date));
    return list;
  }

  @override
  Future<DailyLog> saveLog(DateTime date, Map<String, Object?> fields) async {
    if (error != null) throw error!;
    savedFields.add(fields);
    final old = _get(date);
    var sleep = old.sleepMinutes;
    if (fields['bed_time'] != null && fields['wake_time'] != null) {
      sleep = minutesBetween(
        parseHhmm(fields['bed_time']! as String)!,
        parseHhmm(fields['wake_time']! as String)!,
      );
    }
    final log = DailyLog(
      id: old.id ?? logs.length + 1,
      date: dateOnly(date),
      steps: fields.containsKey('steps') ? fields['steps']! as int : old.steps,
      waterMl: old.waterMl,
      sleepMinutes: sleep,
      bedTime: (fields['bed_time'] as String?) ?? old.bedTime,
      wakeTime: (fields['wake_time'] as String?) ?? old.wakeTime,
      weightKg: fields.containsKey('weight_kg')
          ? (fields['weight_kg'] as num?)?.toDouble()
          : old.weightKg,
      mood: fields.containsKey('mood') ? fields['mood'] as int? : old.mood,
      energy: fields.containsKey('energy')
          ? fields['energy'] as int?
          : old.energy,
      note: fields.containsKey('note') ? fields['note'] as String? : old.note,
      healthScore: fields.containsKey('health_score')
          ? fields['health_score'] as int?
          : old.healthScore,
      waterEntries: old.waterEntries,
    );
    return logs[_key(date)] = log;
  }

  @override
  Future<void> deleteLog(DateTime date) async {
    if (error != null) throw error!;
    if (logs.remove(_key(date)) == null) {
      throw const ApiException('Data tidak ditemukan.', statusCode: 404);
    }
  }

  @override
  Future<({WaterEntry entry, int totalMl})> addWater(
    DateTime date,
    int amountMl,
  ) async {
    if (error != null) throw error!;
    final old = _get(date);
    final entry = WaterEntry(
      id: _nextWaterId++,
      date: dateOnly(date),
      amountMl: amountMl,
      loggedAt: date,
    );
    final updated = old.copyWith(
      waterMl: old.waterMl + amountMl,
      waterEntries: [...old.waterEntries, entry],
    );
    logs[_key(date)] = DailyLog(
      id: old.id ?? logs.length + 1,
      date: updated.date,
      steps: updated.steps,
      waterMl: updated.waterMl,
      sleepMinutes: updated.sleepMinutes,
      mood: updated.mood,
      healthScore: updated.healthScore,
      waterEntries: updated.waterEntries,
    );
    return (entry: entry, totalMl: updated.waterMl);
  }

  @override
  Future<int> deleteWater(int entryId) async {
    if (error != null) throw error!;
    for (final entry in logs.entries) {
      final match = entry.value.waterEntries.where((e) => e.id == entryId);
      if (match.isNotEmpty) {
        final remaining = [
          for (final e in entry.value.waterEntries)
            if (e.id != entryId) e,
        ];
        final total = remaining.fold(0, (sum, e) => sum + e.amountMl);
        logs[entry.key] = entry.value.copyWith(
          waterMl: total,
          waterEntries: remaining,
        );
        return total;
      }
    }
    throw const ApiException('Data tidak ditemukan.', statusCode: 404);
  }

  @override
  Future<DailyLog> syncSteps(DateTime date, int delta) async {
    if (error != null) throw error!;
    stepSyncs.add((date: date, delta: delta));
    final old = _get(date);
    return logs[_key(date)] = old.copyWith(steps: old.steps + delta);
  }
}

/// SettingsRepository palsu.
class FakeSettingsRepository implements SettingsRepository {
  DailyGoals server = const DailyGoals();
  final List<DailyGoals> saved = [];

  @override
  Future<DailyGoals> fetchGoals() async => server;

  @override
  Future<DailyGoals> saveGoals(DailyGoals goals) async {
    saved.add(goals);
    return server = goals;
  }
}

/// MedicationRepository palsu berbasis memori.
class FakeMedicationRepository implements MedicationRepository {
  List<Medication> medications = [];
  List<MedicationDose> doses = [];
  Exception? doseError;
  Exception? error;
  int _nextId = 100;
  MedicationInput? lastInput;

  @override
  Future<List<Medication>> fetchMedications() async {
    if (error != null) throw error!;
    return medications;
  }

  @override
  Future<List<MedicationDose>> fetchTodayDoses() async {
    if (error != null) throw error!;
    return doses;
  }

  Medication _fromInput(int id, MedicationInput input) => Medication(
    id: id,
    name: input.name,
    dosage: input.dosage,
    notes: input.notes,
    startDate: input.startDate,
    endDate: input.endDate,
    daysOfWeek: input.daysOfWeek,
    times: [...input.times]..sort(),
    isActive: input.isActive,
  );

  @override
  Future<Medication> createMedication(MedicationInput input) async {
    if (error != null) throw error!;
    lastInput = input;
    final m = _fromInput(_nextId++, input);
    medications = [...medications, m];
    return m;
  }

  @override
  Future<Medication> updateMedication(int id, MedicationInput input) async {
    if (error != null) throw error!;
    lastInput = input;
    final m = _fromInput(id, input);
    medications = [
      for (final x in medications)
        if (x.id == id) m else x,
    ];
    return m;
  }

  @override
  Future<void> deleteMedication(int id) async {
    if (error != null) throw error!;
    medications = [
      for (final x in medications)
        if (x.id != id) x,
    ];
    doses = [
      for (final d in doses)
        if (d.medicationId != id) d,
    ];
  }

  @override
  Future<MedicationDose> updateDose(int id, DoseStatus status) async {
    if (doseError != null) throw doseError!;
    final dose = doses.firstWhere((d) => d.id == id);
    final updated = dose.copyWith(
      status: status,
      takenAt: DateTime(2026, 12, 3, 10),
    );
    doses = [
      for (final d in doses)
        if (d.id == id) updated else d,
    ];
    return updated;
  }
}

/// Sensor langkah palsu: tes mengirim angka lewat [emit].
class FakeStepCounter implements StepCounter {
  final controller = StreamController<int>.broadcast();

  @override
  Stream<int> get cumulativeSteps => controller.stream;

  void emit(int total) => controller.add(total);
}

MedicationDose testDose({
  int id = 1,
  int medicationId = 10,
  String name = 'Amlodipine',
  int hour = 7,
  DoseStatus status = DoseStatus.pending,
}) => MedicationDose(
  id: id,
  medicationId: medicationId,
  medicationName: name,
  dosage: '5 mg',
  scheduledAt: DateTime(2026, 12, 3, hour),
  status: status,
);

/// EmergencyRepository palsu (tanpa jaringan).
class FakeEmergencyRepository implements EmergencyRepository {
  EmergencyCard? card;
  bool offline = false;

  @override
  EmergencyCard? get cached => card;

  @override
  Future<EmergencyCardResult> fetch() async =>
      EmergencyCardResult(card: card, fromCache: offline);

  @override
  Future<EmergencyCard> save(EmergencyCard value) async => card = value;

  @override
  Future<void> delete() async => card = null;
}
