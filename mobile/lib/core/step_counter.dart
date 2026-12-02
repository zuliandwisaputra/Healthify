import 'package:pedometer/pedometer.dart';

/// Pembungkus sensor langkah (package pedometer) agar bisa diganti versi
/// palsu di tes. Sensor memberi total langkah sejak HP dinyalakan; aplikasi
/// menghitung selisihnya selama aplikasi terbuka (PRD bagian 9: langkah hanya
/// dihitung saat aplikasi berjalan).
class StepCounter {
  const StepCounter();

  /// Total langkah sejak HP dinyalakan. Error jika HP/emulator tidak punya
  /// sensor atau izin aktivitas fisik ditolak.
  Stream<int> get cumulativeSteps =>
      Pedometer.stepCountStream.map((event) => event.steps);
}
