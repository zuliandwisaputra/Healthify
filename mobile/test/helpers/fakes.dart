import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healthify/core/api_client.dart';
import 'package:healthify/core/date_utils.dart';
import 'package:healthify/core/fcm_service.dart';
import 'package:healthify/core/permission_service.dart';
import 'package:healthify/core/prefs_service.dart';
import 'package:healthify/core/realtime_service.dart';
import 'package:healthify/core/step_counter.dart';
import 'package:healthify/models/app_notification.dart';
import 'package:healthify/models/app_user.dart';
import 'package:healthify/models/challenge.dart';
import 'package:healthify/models/circle.dart';
import 'package:healthify/models/daily_goals.dart';
import 'package:healthify/models/daily_log.dart';
import 'package:healthify/models/emergency_card.dart';
import 'package:healthify/models/fasting_mode.dart';
import 'package:healthify/models/medication.dart';
import 'package:healthify/repositories/auth_repo.dart';
import 'package:healthify/repositories/challenge_repo.dart';
import 'package:healthify/repositories/circle_repo.dart';
import 'package:healthify/repositories/emergency_repo.dart';
import 'package:healthify/repositories/health_repo.dart';
import 'package:healthify/repositories/medication_repo.dart';
import 'package:healthify/repositories/notification_repo.dart';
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
  FastingMode serverFasting = const FastingMode();
  final List<DailyGoals> saved = [];
  final List<FastingMode> savedFasting = [];

  /// Diisi → semua panggilan gagal (mis. offline).
  ApiException? error;

  @override
  Future<ServerSettings> fetchSettings() async {
    if (error != null) throw error!;
    return (goals: server, fasting: serverFasting);
  }

  @override
  Future<DailyGoals> saveGoals(DailyGoals goals) async {
    if (error != null) throw error!;
    saved.add(goals);
    return server = goals;
  }

  @override
  Future<FastingMode> saveFasting(FastingMode mode) async {
    if (error != null) throw error!;
    savedFasting.add(mode);
    return serverFasting = mode;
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

  int fetchDosesCalls = 0;

  @override
  Future<List<MedicationDose>> fetchTodayDoses() async {
    fetchDosesCalls++;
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

// ---------------------------------------------------------------- Fase 3

CircleMember testMember({
  int userId = 1,
  String name = 'Sari Wulandari',
  CircleRole role = CircleRole.member,
  bool isMe = false,
  Set<SharedMetric> shared = SharedMetric.defaults,
  MemberToday today = const MemberToday(score: 72, steps: 5400),
  int? nudgesLeft,
}) => CircleMember(
  userId: userId,
  name: name,
  role: role,
  isMe: isMe,
  shared: shared,
  today: today,
  nudgesLeft: isMe ? null : (nudgesLeft ?? 3),
);

/// Circle berisi saya (id 1, pemilik) + [others].
CircleDetail testCircle({
  int id = 7,
  String name = 'Keluarga Wulandari',
  String icon = 'family',
  String inviteCode = 'K7Q2MX',
  bool iAmOwner = true,
  List<CircleMember>? others,
  List<CaregiverLink> caregivers = const [],
}) {
  final me = testMember(
    isMe: true,
    role: iAmOwner ? CircleRole.owner : CircleRole.member,
  );
  final rest =
      others ??
      [
        testMember(
          userId: 2,
          name: 'Budi Santoso',
          role: iAmOwner ? CircleRole.member : CircleRole.owner,
          today: const MemberToday(score: 81, steps: 9100),
        ),
      ];
  return CircleDetail(
    id: id,
    name: name,
    icon: icon,
    inviteCode: inviteCode,
    ownerId: iAmOwner ? 1 : rest.first.userId,
    isOwner: iAmOwner,
    members: iAmOwner ? [me, ...rest] : [rest.first, me, ...rest.skip(1)],
    caregivers: caregivers,
  );
}

CircleActivity testActivity({
  int id = 1,
  ActivityType type = ActivityType.stepsGoal,
  int userId = 2,
  String userName = 'Budi Santoso',
  String message = 'Budi Santoso mencapai 8.000 langkah hari ini',
  String? note,
  DateTime? createdAt,
}) => CircleActivity(
  id: id,
  type: type,
  userId: userId,
  userName: userName,
  message: message,
  note: note,
  createdAt: createdAt ?? DateTime.now().subtract(const Duration(minutes: 5)),
);

/// CircleRepository palsu berbasis memori (sudut pandang user id 1).
class FakeCircleRepository implements CircleRepository {
  /// Circle yang saya ikuti.
  final Map<int, CircleDetail> circles = {};

  /// Circle orang lain yang bisa digabung dengan kode undangan.
  final Map<String, CircleDetail> joinable = {};
  final Map<int, List<CircleActivity>> activities = {};
  final Map<int, PatientToday> patients = {};
  Set<SharedMetric> shared = {...SharedMetric.defaults};
  final List<({int circleId, int toUserId, String? message})> nudges = [];
  final List<({int circleId, int userId})> removed = [];
  Exception? error;
  int _nextId = 50;
  int fetchCircleCalls = 0;
  int fetchActivitiesCalls = 0;
  int fetchPatientCalls = 0;

  void _check() {
    if (error != null) throw error!;
  }

  CircleDetail _find(int id) =>
      circles[id] ??
      (throw const ApiException('Data tidak ditemukan.', statusCode: 404));

  @override
  Future<List<CircleSummary>> fetchCircles() async {
    _check();
    return [for (final c in circles.values) CircleSummary.fromDetail(c)];
  }

  @override
  Future<CircleDetail> fetchCircle(int id) async {
    fetchCircleCalls++;
    _check();
    return _find(id);
  }

  @override
  Future<CircleDetail> createCircle({
    required String name,
    required String icon,
  }) async {
    _check();
    final id = _nextId++;
    final circle = testCircle(
      id: id,
      name: name.trim(),
      icon: icon,
      inviteCode: 'NEW${id}X',
      others: const [],
    );
    return circles[id] = circle;
  }

  @override
  Future<CircleDetail> updateCircle(
    int id, {
    String? name,
    String? icon,
    bool regenerateCode = false,
  }) async {
    _check();
    final old = _find(id);
    return circles[id] = CircleDetail(
      id: id,
      name: name ?? old.name,
      icon: icon ?? old.icon,
      inviteCode: regenerateCode
          ? 'R${old.inviteCode.substring(1)}'
          : old.inviteCode,
      ownerId: old.ownerId,
      isOwner: old.isOwner,
      members: old.members,
      caregivers: old.caregivers,
    );
  }

  @override
  Future<void> deleteCircle(int id) async {
    _check();
    _find(id);
    circles.remove(id);
  }

  @override
  Future<CircleDetail> joinCircle(String inviteCode) async {
    _check();
    final circle = joinable.remove(inviteCode.trim().toUpperCase());
    if (circle == null) {
      throw const ApiException(
        'Kode undangan tidak ditemukan. Periksa lagi kodenya.',
        statusCode: 422,
      );
    }
    return circles[circle.id] = circle;
  }

  @override
  Future<void> removeMember(int circleId, int userId) async {
    _check();
    final old = _find(circleId);
    removed.add((circleId: circleId, userId: userId));
    if (userId == 1) {
      circles.remove(circleId);
      return;
    }
    circles[circleId] = old.copyWith(
      members: [
        for (final m in old.members)
          if (m.userId != userId) m,
      ],
    );
  }

  @override
  Future<CircleDetail> assignCaregiver(
    int circleId, {
    required int caregiverId,
    required int patientId,
  }) async {
    _check();
    final old = _find(circleId);
    String nameOf(int id) => old.memberById(id)!.name;
    return circles[circleId] = old.copyWith(
      caregivers: [
        ...old.caregivers,
        CaregiverLink(
          id: 900 + old.caregivers.length,
          caregiverId: caregiverId,
          caregiverName: nameOf(caregiverId),
          patientId: patientId,
          patientName: nameOf(patientId),
        ),
      ],
    );
  }

  @override
  Future<void> removeCaregiver(int linkId) async {
    _check();
    for (final entry in circles.entries) {
      circles[entry.key] = entry.value.copyWith(
        caregivers: [
          for (final c in entry.value.caregivers)
            if (c.id != linkId) c,
        ],
      );
    }
  }

  @override
  Future<PatientToday> fetchPatientToday(int patientId) async {
    fetchPatientCalls++;
    _check();
    return patients[patientId] ??
        (throw const ApiException('Data tidak ditemukan.', statusCode: 404));
  }

  @override
  Future<FeedPage> fetchActivities(int circleId, {int? beforeId}) async {
    fetchActivitiesCalls++;
    _check();
    final all = activities[circleId] ?? const <CircleActivity>[];
    final items = [
      for (final a in all)
        if (beforeId == null || a.id < beforeId) a,
    ].take(30).toList();
    final more = items.length == 30 && all.last.id < items.last.id;
    return FeedPage(items: items, nextBeforeId: more ? items.last.id : null);
  }

  @override
  Future<int> nudge(int circleId, int toUserId, {String? message}) async {
    _check();
    final sent = nudges
        .where((n) => n.circleId == circleId && n.toUserId == toUserId)
        .length;
    if (sent >= 3) {
      throw const ApiException(
        'Kamu sudah mencolek 3 kali hari ini. Coba lagi besok.',
        statusCode: 429,
      );
    }
    nudges.add((circleId: circleId, toUserId: toUserId, message: message));
    return 2 - sent;
  }

  @override
  Future<Set<SharedMetric>> fetchSharedMetrics() async {
    _check();
    return shared;
  }

  @override
  Future<Set<SharedMetric>> saveSharedMetrics(Set<SharedMetric> metrics) async {
    _check();
    return shared = {...metrics};
  }
}

Challenge testChallenge({
  int id = 30,
  int circleId = 7,
  String title = '7 hari 8.000 langkah',
  ChallengeMetric metric = ChallengeMetric.steps,
  int dailyTarget = 8000,
  ChallengeStatus status = ChallengeStatus.active,
  int durationDays = 7,
  int currentDay = 3,
  bool joined = true,
  int? myProgress = 21400,
  int participantCount = 2,
  int creatorId = 1,
  bool canEdit = false,
  bool canDelete = true,
}) {
  final today = dateOnly(DateTime.now());
  final start = switch (status) {
    ChallengeStatus.upcoming => today.add(const Duration(days: 2)),
    ChallengeStatus.active => today.subtract(Duration(days: currentDay - 1)),
    ChallengeStatus.finished => today.subtract(
      Duration(days: durationDays + 1),
    ),
  };
  return Challenge(
    id: id,
    circleId: circleId,
    circleName: 'Keluarga Wulandari',
    creatorId: creatorId,
    creatorName: creatorId == 1 ? 'Sari Wulandari' : 'Budi Santoso',
    title: title,
    metric: metric,
    dailyTarget: dailyTarget,
    startDate: start,
    endDate: start.add(Duration(days: durationDays - 1)),
    durationDays: durationDays,
    currentDay: status == ChallengeStatus.upcoming ? 0 : currentDay,
    status: status,
    participantCount: participantCount,
    joined: joined,
    myProgress: joined ? myProgress : null,
    canEdit: canEdit,
    canDelete: canDelete,
  );
}

/// ChallengeRepository palsu berbasis memori.
class FakeChallengeRepository implements ChallengeRepository {
  final Map<int, Challenge> challenges = {};
  final Map<int, List<LeaderboardEntry>> entries = {};
  int fetchLeaderboardCalls = 0;
  ChallengeInput? lastInput;
  Exception? error;
  int _nextId = 300;

  void _check() {
    if (error != null) throw error!;
  }

  Challenge _find(int id) =>
      challenges[id] ??
      (throw const ApiException('Data tidak ditemukan.', statusCode: 404));

  Challenge _copy(Challenge c, {required bool joined, int? participants}) =>
      Challenge(
        id: c.id,
        circleId: c.circleId,
        circleName: c.circleName,
        creatorId: c.creatorId,
        creatorName: c.creatorName,
        title: c.title,
        metric: c.metric,
        dailyTarget: c.dailyTarget,
        startDate: c.startDate,
        endDate: c.endDate,
        durationDays: c.durationDays,
        currentDay: c.currentDay,
        status: c.status,
        participantCount: participants ?? c.participantCount,
        joined: joined,
        myProgress: joined ? (c.myProgress ?? 0) : null,
        canEdit: c.canEdit,
        canDelete: c.canDelete,
      );

  Challenge _fromInput(int id, ChallengeInput input) {
    final today = dateOnly(DateTime.now());
    final started = !dateOnly(input.startDate).isAfter(today);
    return Challenge(
      id: id,
      circleId: input.circleId,
      circleName: 'Keluarga Wulandari',
      creatorId: 1,
      creatorName: 'Sari Wulandari',
      title: input.title.trim(),
      metric: input.metric,
      dailyTarget: input.dailyTarget,
      startDate: dateOnly(input.startDate),
      endDate: input.endDate,
      durationDays: input.durationDays,
      currentDay: started ? 1 : 0,
      status: started ? ChallengeStatus.active : ChallengeStatus.upcoming,
      participantCount: 1,
      joined: true,
      myProgress: 0,
      canEdit: !started,
      canDelete: true,
    );
  }

  @override
  Future<List<Challenge>> fetchChallenges(int circleId) async {
    _check();
    return [
      for (final c in challenges.values)
        if (c.circleId == circleId) c,
    ];
  }

  @override
  Future<Challenge> createChallenge(ChallengeInput input) async {
    _check();
    lastInput = input;
    final c = _fromInput(_nextId++, input);
    entries[c.id] = [
      const LeaderboardEntry(
        rank: 1,
        userId: 1,
        name: 'Sari Wulandari',
        totalProgress: 0,
        daysMet: 0,
        isMe: true,
      ),
    ];
    return challenges[c.id] = c;
  }

  @override
  Future<Challenge> updateChallenge(int id, ChallengeInput input) async {
    _check();
    _find(id);
    lastInput = input;
    return challenges[id] = _fromInput(id, input);
  }

  @override
  Future<void> deleteChallenge(int id) async {
    _check();
    _find(id);
    challenges.remove(id);
  }

  @override
  Future<Challenge> joinChallenge(int id) async {
    _check();
    final c = _find(id);
    final list = entries[id] ??= [];
    list.add(
      LeaderboardEntry(
        rank: list.length + 1,
        userId: 1,
        name: 'Sari Wulandari',
        totalProgress: 0,
        daysMet: 0,
        isMe: true,
      ),
    );
    return challenges[id] = _copy(
      c,
      joined: true,
      participants: c.participantCount + 1,
    );
  }

  @override
  Future<Challenge> leaveChallenge(int id) async {
    _check();
    final c = _find(id);
    entries[id]?.removeWhere((e) => e.isMe);
    return challenges[id] = _copy(
      c,
      joined: false,
      participants: c.participantCount - 1,
    );
  }

  @override
  Future<Leaderboard> fetchLeaderboard(int id) async {
    fetchLeaderboardCalls++;
    _check();
    return Leaderboard(challenge: _find(id), entries: entries[id] ?? const []);
  }
}

// ---------------------------------------------------------------- Fase 4

AppNotification testNotification({
  int id = 1,
  NotificationKind kind = NotificationKind.nudge,
  String title = 'Budi mencolekmu',
  String body = 'Ayo semangat jaga kesehatan hari ini!',
  String? route = '/circle?select=1',
  DateTime? createdAt,
  bool read = false,
}) {
  final at = createdAt ?? DateTime.now().subtract(const Duration(minutes: 5));
  return AppNotification(
    id: id,
    kind: kind,
    title: title,
    body: body,
    route: route,
    createdAt: at,
    readAt: read ? at : null,
  );
}

/// NotificationRepository palsu berbasis memori (Kotak Notifikasi + FID).
class FakeNotificationRepository implements NotificationRepository {
  List<AppNotification> items = [];

  /// Ukuran halaman (server memakai 30).
  int pageSize = 30;
  Exception? error;

  /// Jika diisi, hanya aksi ubah/hapus yang gagal (muat tetap berhasil).
  Exception? writeError;

  final List<String> registered = [];
  final List<String> unregistered = [];
  final List<int?> fetchedBefore = [];
  final List<int> markedRead = [];
  int markAllCalls = 0;
  final List<int> deleted = [];

  int get _unread => items.where((item) => !item.isRead).length;

  void _check([Exception? override]) {
    final e = override ?? error;
    if (e != null) throw e;
  }

  @override
  Future<NotificationPage> fetchNotifications({int? beforeId}) async {
    _check();
    fetchedBefore.add(beforeId);
    final sorted = [...items]..sort((a, b) => b.id.compareTo(a.id));
    final rest = [
      for (final item in sorted)
        if (beforeId == null || item.id < beforeId) item,
    ];
    final page = rest.take(pageSize).toList();
    return NotificationPage(
      items: page,
      unreadCount: _unread,
      nextBeforeId: rest.length > pageSize ? page.last.id : null,
    );
  }

  @override
  Future<void> markRead(int id) async {
    _check(writeError);
    markedRead.add(id);
    items = [
      for (final item in items)
        item.id == id ? item.markedRead(DateTime.now()) : item,
    ];
  }

  @override
  Future<void> markAllRead() async {
    _check(writeError);
    markAllCalls++;
    items = [for (final item in items) item.markedRead(DateTime.now())];
  }

  @override
  Future<void> delete(int id) async {
    _check(writeError);
    deleted.add(id);
    items = [
      for (final item in items)
        if (item.id != id) item,
    ];
  }

  @override
  Future<void> registerDevice(
    String installationId, {
    String? deviceName,
  }) async {
    _check();
    registered.add(installationId);
  }

  @override
  Future<void> unregisterDevice(String installationId) async {
    _check();
    unregistered.add(installationId);
  }
}

/// PushService palsu: tes memicu FID, pesan foreground, dan notifikasi diketuk.
class FakePushService implements PushService {
  FakePushService({this.fidOnRegister = 'fid-test-1', this.launchMessage});

  /// FID yang "diberikan Firebase" saat register(); null = tidak ada.
  String? fidOnRegister;
  PushMessage? launchMessage;
  String? _fid;
  int registerCalls = 0;
  int unregisterCalls = 0;

  final _registered = StreamController<String>.broadcast();
  final _foreground = StreamController<PushMessage>.broadcast();
  final _opened = StreamController<PushMessage>.broadcast();

  @override
  String? get installationId => _fid;

  @override
  String get deviceName => 'HP Tes';

  @override
  Stream<String> get onRegistered => _registered.stream;

  @override
  Stream<PushMessage> get onForegroundMessage => _foreground.stream;

  @override
  Stream<PushMessage> get onOpened => _opened.stream;

  @override
  Future<void> init() async {}

  @override
  Future<void> register() async {
    registerCalls++;
    final fid = fidOnRegister;
    if (fid != null) emitRegistered(fid);
  }

  @override
  Future<void> unregister() async {
    unregisterCalls++;
    _fid = null;
  }

  @override
  Future<PushMessage?> takeLaunchMessage() async {
    final message = launchMessage;
    launchMessage = null;
    return message;
  }

  /// FID baru dari Firebase (mis. setelah register atau FID berganti).
  void emitRegistered(String fid) {
    _fid = fid;
    _registered.add(fid);
  }

  void emitForeground([PushMessage message = const PushMessage()]) =>
      _foreground.add(message);

  /// Pengguna mengetuk notifikasi di panel HP.
  void tapNotification(String route, {int? notificationId}) =>
      _opened.add(PushMessage(route: route, notificationId: notificationId));
}

// ---------------------------------------------------------------- Fase 5

/// RealtimeService palsu: event WebSocket dikirim manual dengan [emit].
class FakeRealtimeService implements RealtimeService {
  FakeRealtimeService({this._status = RealtimeStatus.connected});

  RealtimeStatus _status;
  final _statusController = StreamController<RealtimeStatus>.broadcast();
  final _reconnectedController = StreamController<void>.broadcast();
  final Map<String, List<RealtimeHandler>> _handlers = {};
  final List<String> connected = [];
  int disconnectCalls = 0;
  int resumeCalls = 0;

  /// Channel yang sedang didengarkan (minimal satu pendengar).
  Set<String> get channels => {
    for (final entry in _handlers.entries)
      if (entry.value.isNotEmpty) entry.key,
  };

  int listenerCount(String channel) => _handlers[channel]?.length ?? 0;

  set status(RealtimeStatus value) {
    _status = value;
    _statusController.add(value);
  }

  /// Seolah server Reverb mengirim event ke [channel].
  void emit(String channel, String name, Map<String, dynamic> data) {
    for (final handler in [...?_handlers[channel]]) {
      handler(RealtimeEvent(channel: channel, name: name, data: data));
    }
  }

  /// Seolah koneksi putus lalu tersambung lagi.
  void reconnect() => _reconnectedController.add(null);

  @override
  RealtimeStatus get status => _status;

  @override
  Stream<RealtimeStatus> get statusChanges => _statusController.stream;

  @override
  Stream<void> get onReconnected => _reconnectedController.stream;

  @override
  Future<void> connect(String authToken) async => connected.add(authToken);

  @override
  Future<void> disconnect() async => disconnectCalls++;

  @override
  void resume() => resumeCalls++;

  @override
  RealtimeListener listen(String channel, RealtimeHandler handler) {
    final handlers = _handlers.putIfAbsent(channel, () => []);
    // Dibungkus agar fungsi yang sama bisa didaftarkan dua kali.
    void wrapper(RealtimeEvent event) => handler(event);
    handlers.add(wrapper);
    return RealtimeListener(() => handlers.remove(wrapper));
  }
}

/// Isi event `ActivityCreated` (sama dengan item feed dari server).
Map<String, dynamic> activityJson({
  int id = 9,
  int circleId = 7,
  String type = 'steps_goal',
  int userId = 2,
  String userName = 'Budi Santoso',
  String message = 'Budi Santoso mencapai 8.000 langkah hari ini',
}) => {
  'id': id,
  'circle_id': circleId,
  'type': type,
  'user': {'id': userId, 'name': userName, 'avatar_url': null},
  'message': message,
  'note': null,
  'payload': null,
  'created_at': DateTime.now().toUtc().toIso8601String(),
};

/// Isi `dose` di event `MedicationStatusChanged`.
Map<String, dynamic> doseJson({
  int id = 1,
  String status = 'taken',
  int hour = 7,
  String name = 'Amlodipine',
}) => {
  'id': id,
  'medication_id': 10,
  'medication_name': name,
  'dosage': '5 mg',
  'scheduled_at': DateTime(2026, 12, 3, hour).toIso8601String(),
  'status': status,
  'taken_at': status == 'taken'
      ? DateTime(2026, 12, 3, hour, 5).toIso8601String()
      : null,
};
