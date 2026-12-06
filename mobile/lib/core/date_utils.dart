import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// Tanggal tanpa jam (00:00 waktu lokal).
DateTime dateOnly(DateTime date) => DateTime(date.year, date.month, date.day);

bool isSameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// Format tanggal untuk URL/JSON API: `2026-12-03`.
String apiDate(DateTime date) => DateFormat('yyyy-MM-dd').format(date);

/// `2026-12-03` → DateTime lokal 00:00.
DateTime parseApiDate(String value) => dateOnly(DateTime.parse(value));

/// "Hari ini", "Kemarin", atau "Senin, 1 Des".
String dayLabel(DateTime date, {DateTime? now}) {
  final today = dateOnly(now ?? DateTime.now());
  final day = dateOnly(date);
  if (day == today) return 'Hari ini';
  if (day == today.subtract(const Duration(days: 1))) return 'Kemarin';
  return DateFormat('EEEE, d MMM', 'id').format(day);
}

/// 8000 → "8.000".
String thousands(num value) => NumberFormat.decimalPattern('id').format(value);

/// 450 → "7 jam 30 mnt".
String sleepDuration(int minutes) {
  final h = minutes ~/ 60;
  final m = minutes % 60;
  if (h == 0) return '$m mnt';
  return m == 0 ? '$h jam' : '$h jam $m mnt';
}

/// TimeOfDay → "07:05".
String hhmm(TimeOfDay time) =>
    '${time.hour.toString().padLeft(2, '0')}:'
    '${time.minute.toString().padLeft(2, '0')}';

/// TimeOfDay → "07.05" (format jam Indonesia, untuk ditampilkan).
String clockLabel(TimeOfDay time) =>
    DateFormat.Hm('id').format(DateTime(2000, 1, 1, time.hour, time.minute));

/// "07:05" → TimeOfDay (null jika kosong/tidak valid).
TimeOfDay? parseHhmm(String? value) {
  if (value == null) return null;
  final parts = value.split(':');
  if (parts.length < 2) return null;
  final h = int.tryParse(parts[0]);
  final m = int.tryParse(parts[1]);
  if (h == null || m == null) return null;
  return TimeOfDay(hour: h, minute: m);
}

/// Durasi tidur dari jam tidur & bangun (melewati tengah malam aman).
int minutesBetween(TimeOfDay bed, TimeOfDay wake) {
  final start = bed.hour * 60 + bed.minute;
  final end = wake.hour * 60 + wake.minute;
  return (end - start + 1440) % 1440;
}
