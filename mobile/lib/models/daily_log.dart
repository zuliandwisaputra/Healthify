import '../core/date_utils.dart';

/// Satu kali input minum air (bisa dihapus jika salah input).
class WaterEntry {
  const WaterEntry({
    required this.id,
    required this.date,
    required this.amountMl,
    required this.loggedAt,
  });

  factory WaterEntry.fromJson(Map<String, dynamic> json) => WaterEntry(
    id: json['id'] as int,
    date: parseApiDate(json['log_date'] as String),
    amountMl: json['amount_ml'] as int,
    loggedAt: DateTime.parse(json['logged_at'] as String).toLocal(),
  );

  final int id;
  final DateTime date;
  final int amountMl;
  final DateTime loggedAt;
}

/// Catatan harian (respons `GET /api/daily-logs/{date}`).
/// [id] null berarti tanggal itu belum pernah dicatat.
class DailyLog {
  const DailyLog({
    required this.date,
    this.id,
    this.steps = 0,
    this.waterMl = 0,
    this.sleepMinutes,
    this.bedTime,
    this.wakeTime,
    this.weightKg,
    this.mood,
    this.energy,
    this.note,
    this.healthScore,
    this.waterEntries = const [],
  });

  factory DailyLog.empty(DateTime date) => DailyLog(date: dateOnly(date));

  factory DailyLog.fromJson(Map<String, dynamic> json) => DailyLog(
    id: json['id'] as int?,
    date: parseApiDate(json['log_date'] as String),
    steps: json['steps'] as int? ?? 0,
    waterMl: json['water_ml'] as int? ?? 0,
    sleepMinutes: json['sleep_minutes'] as int?,
    bedTime: json['bed_time'] as String?,
    wakeTime: json['wake_time'] as String?,
    weightKg: (json['weight_kg'] as num?)?.toDouble(),
    mood: json['mood'] as int?,
    energy: json['energy'] as int?,
    note: json['note'] as String?,
    healthScore: json['health_score'] as int?,
    waterEntries: [
      for (final e in (json['water_entries'] as List<dynamic>? ?? []))
        WaterEntry.fromJson(e as Map<String, dynamic>),
    ],
  );

  final int? id;
  final DateTime date;
  final int steps;
  final int waterMl;
  final int? sleepMinutes;

  /// "HH:mm"
  final String? bedTime;
  final String? wakeTime;
  final double? weightKg;
  final int? mood;
  final int? energy;
  final String? note;
  final int? healthScore;
  final List<WaterEntry> waterEntries;

  bool get isSaved => id != null;

  /// Ada data yang sudah dicatat (untuk menyembunyikan hari kosong di Riwayat).
  bool get hasData =>
      steps > 0 ||
      waterMl > 0 ||
      sleepMinutes != null ||
      weightKg != null ||
      mood != null;

  DailyLog copyWith({
    int? steps,
    int? waterMl,
    int? healthScore,
    List<WaterEntry>? waterEntries,
  }) => DailyLog(
    id: id,
    date: date,
    steps: steps ?? this.steps,
    waterMl: waterMl ?? this.waterMl,
    sleepMinutes: sleepMinutes,
    bedTime: bedTime,
    wakeTime: wakeTime,
    weightKg: weightKg,
    mood: mood,
    energy: energy,
    note: note,
    healthScore: healthScore ?? this.healthScore,
    waterEntries: waterEntries ?? this.waterEntries,
  );
}

/// Satu hari di grafik 7 hari (PRD FR-2.3). `null` = belum dicatat.
class DayStat {
  const DayStat({required this.date, this.score, this.steps});

  final DateTime date;

  /// Skor Sehat 0–100.
  final int? score;
  final int? steps;
}
