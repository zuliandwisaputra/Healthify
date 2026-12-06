import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healthify/models/fasting_mode.dart';

/// Mode Puasa (FR-7.2): rentang minum berbuka → sahur dan pembagian target
/// air harus sama dengan jadwal pengingat N3 di server
/// (`WaterReminderSchedule`: mulai saat berbuka, tiap 2 jam, sampai sahur).
void main() {
  const ramadan = FastingMode(
    enabled: true,
    sahur: TimeOfDay(hour: 4, minute: 30),
    iftar: TimeOfDay(hour: 18, minute: 0),
  );

  test('JSON memakai nama kolom user_settings', () {
    expect(ramadan.toJson(), {
      'fasting_enabled': true,
      'sahur_time': '04:30',
      'iftar_time': '18:00',
    });
    expect(FastingMode.fromJson(ramadan.toJson()), ramadan);
  });

  test('server belum mengisi jam → jam bawaan 04.30 & 18.00', () {
    final mode = FastingMode.fromJson(const {
      'fasting_enabled': false,
      'sahur_time': null,
      'iftar_time': null,
    });

    expect(mode, const FastingMode());
    expect(mode.sahur, const TimeOfDay(hour: 4, minute: 30));
    expect(mode.iftar, const TimeOfDay(hour: 18, minute: 0));
  });

  test('rentang minum melewati tengah malam', () {
    expect(ramadan.drinkingWindow, const Duration(hours: 10, minutes: 30));
  });

  test('pengingat 18.00, 20.00, … 04.00 → 6 kali', () {
    expect(ramadan.reminderCount, 6);
  });

  test('target dibagi rata & dibulatkan ke 50 ml', () {
    expect(ramadan.waterPerReminder(2000), 350); // 2000 / 6 = 333
    expect(ramadan.waterPerReminder(3000), 500);
    expect(ramadan.waterPerReminder(1000), 150); // 167 → 150
  });

  test('rentang tepat kelipatan 2 jam: pengingat di jam sahur ikut', () {
    const mode = FastingMode(
      enabled: true,
      sahur: TimeOfDay(hour: 4, minute: 0),
      iftar: TimeOfDay(hour: 18, minute: 0),
    );

    expect(mode.reminderCount, 6); // 18, 20, 22, 00, 02, 04
  });
}
