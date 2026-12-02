/// Rumus Skor Sehat 0–100 (PRD M2). Identik dengan
/// backend/app/Support/HealthScore.php — kasus ujinya pun sama.
///
/// Tiap komponen = bobot × min(capaian/target, 1):
/// langkah 25, air 20, tidur 20 (penuh di 7–9 jam), mood 15, obat 20.
/// Jika user tidak punya jadwal obat hari ini, 80 poin lainnya diskalakan
/// ke 100. Komponen yang belum dicatat bernilai 0.
class HealthScore {
  const HealthScore._({
    required this.steps,
    required this.water,
    required this.sleep,
    required this.mood,
    required this.medication,
  });

  factory HealthScore.calculate({
    required int steps,
    required int stepGoal,
    required int waterMl,
    required int waterGoalMl,
    required int? sleepMinutes,
    required int? mood,
    required int dosesTaken,
    required int dosesTotal,
  }) => HealthScore._(
    steps: stepsWeight * _ratio(steps, stepGoal),
    water: waterWeight * _ratio(waterMl, waterGoalMl),
    sleep: sleepWeight * sleepRatio(sleepMinutes),
    mood: mood == null ? 0 : moodWeight * _ratio(mood, 5),
    medication: dosesTotal == 0
        ? null
        : medicationWeight * _ratio(dosesTaken, dosesTotal),
  );

  static const stepsWeight = 25.0;
  static const waterWeight = 20.0;
  static const sleepWeight = 20.0;
  static const moodWeight = 15.0;
  static const medicationWeight = 20.0;

  /// Poin per komponen (sebelum penskalaan).
  final double steps;
  final double water;
  final double sleep;
  final double mood;

  /// `null` jika tidak ada jadwal obat hari ini.
  final double? medication;

  bool get hasMedication => medication != null;

  /// Skor akhir 0–100 (dibulatkan seperti `round()` di PHP).
  int get total {
    final base = steps + water + sleep + mood;
    final raw = medication == null ? base * 100 / 80 : base + medication!;
    return _roundHalfUp(raw);
  }

  /// Label singkat untuk Beranda.
  String get label => switch (total) {
    >= 85 => 'Luar biasa',
    >= 70 => 'Baik',
    >= 50 => 'Cukup',
    >= 25 => 'Perlu ditingkatkan',
    _ => 'Yuk mulai mencatat',
  };

  /// Tidur penuh di 7–9 jam; di bawahnya jam/7, di atasnya 9/jam.
  static double sleepRatio(int? minutes) {
    if (minutes == null || minutes <= 0) return 0;
    final hours = minutes / 60;
    if (hours < 7) return hours / 7;
    if (hours > 9) return 9 / hours;
    return 1;
  }

  static double _ratio(num value, num target) {
    if (target <= 0) return 0;
    return (value / target).clamp(0, 1).toDouble();
  }

  /// `num.round()` Dart & `round()` PHP sama-sama membulatkan .5 menjauhi nol.
  static int _roundHalfUp(double value) => value.round();
}
