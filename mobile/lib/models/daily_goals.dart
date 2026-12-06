/// Target harian pengguna (PRD M2 & FR-1.4). Disimpan di SharedPreferences
/// key `daily_goals`, dan mulai Fase 2 disinkron ke tabel `user_settings`.
class DailyGoals {
  const DailyGoals({
    this.steps = defaultSteps,
    this.waterMl = defaultWaterMl,
    this.sleepMinutes = defaultSleepMinutes,
  });

  factory DailyGoals.fromJson(Map<String, dynamic> json) => DailyGoals(
    steps: json['step_goal'] as int? ?? defaultSteps,
    waterMl: json['water_goal_ml'] as int? ?? defaultWaterMl,
    sleepMinutes: json['sleep_goal_min'] as int? ?? defaultSleepMinutes,
  );

  static const defaultSteps = 8000;
  static const defaultWaterMl = 2000;
  static const defaultSleepMinutes = 480;

  final int steps;
  final int waterMl;
  final int sleepMinutes;

  /// Nama key JSON sama dengan kolom `user_settings` di server.
  Map<String, dynamic> toJson() => {
    'step_goal': steps,
    'water_goal_ml': waterMl,
    'sleep_goal_min': sleepMinutes,
  };

  DailyGoals copyWith({int? steps, int? waterMl, int? sleepMinutes}) =>
      DailyGoals(
        steps: steps ?? this.steps,
        waterMl: waterMl ?? this.waterMl,
        sleepMinutes: sleepMinutes ?? this.sleepMinutes,
      );

  @override
  bool operator ==(Object other) =>
      other is DailyGoals &&
      other.steps == steps &&
      other.waterMl == waterMl &&
      other.sleepMinutes == sleepMinutes;

  @override
  int get hashCode => Object.hash(steps, waterMl, sleepMinutes);
}
