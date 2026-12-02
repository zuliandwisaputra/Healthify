import 'package:flutter_test/flutter_test.dart';
import 'package:healthify/core/health_score.dart';

/// Kasus yang sama persis diuji di backend/tests/Unit/HealthScoreTest.php
/// agar rumus aplikasi dan server selalu identik.
void main() {
  int score(List<int?> v) => HealthScore.calculate(
    steps: v[0]!,
    stepGoal: v[1]!,
    waterMl: v[2]!,
    waterGoalMl: v[3]!,
    sleepMinutes: v[4],
    mood: v[5],
    dosesTaken: v[6]!,
    dosesTotal: v[7]!,
  ).total;

  // [langkah, target langkah, air, target air, menit tidur, mood, dosis diminum, total dosis]
  const cases = <String, (List<int?>, int)>{
    'semua penuh dengan obat': ([8000, 8000, 2000, 2000, 480, 5, 2, 2], 100),
    'semua penuh tanpa obat': ([9000, 8000, 2500, 2000, 480, 5, 0, 0], 100),
    'belum mencatat apa pun': ([0, 8000, 0, 2000, null, null, 0, 1], 0),
    'setengah langkah & air, tanpa obat': (
      [4000, 8000, 1000, 2000, 480, 5, 0, 0],
      72,
    ),
    'tidur 6 jam': ([8000, 8000, 2000, 2000, 360, 5, 1, 1], 97),
    'tidur 10 jam': ([8000, 8000, 2000, 2000, 600, 5, 1, 1], 98),
    'mood 3, satu dari dua dosis': ([8000, 8000, 2000, 2000, 480, 3, 1, 2], 84),
  };

  cases.forEach((name, testCase) {
    test(name, () => expect(score(testCase.$1), testCase.$2));
  });

  test('tidur penuh di rentang 7–9 jam', () {
    expect(HealthScore.sleepRatio(420), 1);
    expect(HealthScore.sleepRatio(540), 1);
    expect(HealthScore.sleepRatio(360), closeTo(6 / 7, 0.0001));
    expect(HealthScore.sleepRatio(600), closeTo(0.9, 0.0001));
    expect(HealthScore.sleepRatio(null), 0);
  });

  test('rincian komponen & label', () {
    final s = HealthScore.calculate(
      steps: 4000,
      stepGoal: 8000,
      waterMl: 2000,
      waterGoalMl: 2000,
      sleepMinutes: 480,
      mood: null,
      dosesTaken: 0,
      dosesTotal: 2,
    );

    expect(s.steps, 12.5);
    expect(s.water, 20);
    expect(s.sleep, 20);
    expect(s.mood, 0);
    expect(s.medication, 0);
    expect(s.hasMedication, isTrue);
    expect(s.total, 53);
    expect(s.label, 'Cukup');
  });

  test('tanpa jadwal obat, komponen obat tidak ditampilkan', () {
    final s = HealthScore.calculate(
      steps: 8000,
      stepGoal: 8000,
      waterMl: 0,
      waterGoalMl: 2000,
      sleepMinutes: null,
      mood: null,
      dosesTaken: 0,
      dosesTotal: 0,
    );
    expect(s.hasMedication, isFalse);
    expect(s.total, 31); // 25 × 100/80 = 31,25
  });
}
