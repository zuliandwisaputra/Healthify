import 'package:flutter/material.dart';

import '../core/date_utils.dart';

/// Mode Puasa (PRD M7, FR-7.2–7.3): saat aktif, pengingat minum (N3) pindah
/// ke rentang jam berbuka → jam sahur, dan target air dibagi ke rentang itu.
///
/// Disimpan di SharedPreferences key `fasting_mode` (JSON) dan disinkron ke
/// tabel `user_settings` agar scheduler server tahu. Nama key JSON sama dengan
/// kolom server, seperti [DailyGoals].
class FastingMode {
  const FastingMode({
    this.enabled = false,
    this.sahur = defaultSahur,
    this.iftar = defaultIftar,
  });

  factory FastingMode.fromJson(Map<String, dynamic> json) => FastingMode(
    enabled: json['fasting_enabled'] as bool? ?? false,
    sahur: parseHhmm(json['sahur_time'] as String?) ?? defaultSahur,
    iftar: parseHhmm(json['iftar_time'] as String?) ?? defaultIftar,
  );

  static const defaultSahur = TimeOfDay(hour: 4, minute: 30);
  static const defaultIftar = TimeOfDay(hour: 18, minute: 0);

  /// Jarak antar pengingat minum, sama dengan server
  /// (`HEALTHIFY_WATER_REMINDER_INTERVAL_MINUTES`, default 120).
  static const reminderInterval = Duration(minutes: 120);

  final bool enabled;

  /// Jam sahur = akhir rentang minum.
  final TimeOfDay sahur;

  /// Jam berbuka = awal rentang minum.
  final TimeOfDay iftar;

  Map<String, dynamic> toJson() => {
    'fasting_enabled': enabled,
    'sahur_time': hhmm(sahur),
    'iftar_time': hhmm(iftar),
  };

  /// Lama rentang minum dari berbuka sampai sahur (melewati tengah malam).
  Duration get drinkingWindow {
    final start = iftar.hour * 60 + iftar.minute;
    final end = sahur.hour * 60 + sahur.minute;
    final minutes = (end - start) % (24 * 60);
    return Duration(minutes: minutes == 0 ? 24 * 60 : minutes);
  }

  /// Banyaknya pengingat di rentang itu: tepat saat berbuka, lalu tiap 2 jam
  /// selama belum lewat jam sahur (sama dengan `WaterReminderSchedule`).
  int get reminderCount =>
      drinkingWindow.inMinutes ~/ reminderInterval.inMinutes + 1;

  /// Target air dibagi rata ke tiap pengingat, dibulatkan ke 50 ml terdekat.
  int waterPerReminder(int goalMl) {
    final share = goalMl / reminderCount;
    return ((share / 50).round() * 50).clamp(50, goalMl);
  }

  FastingMode copyWith({bool? enabled, TimeOfDay? sahur, TimeOfDay? iftar}) =>
      FastingMode(
        enabled: enabled ?? this.enabled,
        sahur: sahur ?? this.sahur,
        iftar: iftar ?? this.iftar,
      );

  @override
  bool operator ==(Object other) =>
      other is FastingMode &&
      other.enabled == enabled &&
      other.sahur == sahur &&
      other.iftar == iftar;

  @override
  int get hashCode => Object.hash(enabled, sahur, iftar);
}
