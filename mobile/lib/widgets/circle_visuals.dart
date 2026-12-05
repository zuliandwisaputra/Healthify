import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../core/date_utils.dart';
import '../models/challenge.dart';
import '../models/circle.dart';

/// Pilihan ikon circle (sama dengan `Circle::ICONS` di server).
const circleIcons = <String, (IconData, String)>{
  'family': (Icons.family_restroom_rounded, 'Keluarga'),
  'friends': (Icons.groups_rounded, 'Teman'),
  'heart': (Icons.favorite_rounded, 'Tersayang'),
  'home': (Icons.home_rounded, 'Rumah'),
  'school': (Icons.school_rounded, 'Sekolah'),
  'work': (Icons.work_rounded, 'Kantor'),
  'sports': (Icons.directions_run_rounded, 'Olahraga'),
  'nature': (Icons.park_rounded, 'Alam'),
};

IconData circleIcon(String key) =>
    (circleIcons[key] ?? circleIcons['family']!).$1;

/// Ikon & warna kategori untuk satu jenis aktivitas feed.
(IconData, Color) activityVisual(ActivityType type, AppPalette p) =>
    switch (type) {
      ActivityType.stepsGoal => (Icons.directions_walk_rounded, p.steps),
      ActivityType.waterGoal => (Icons.water_drop_rounded, p.water),
      ActivityType.medicationTaken => (Icons.medication_rounded, p.med),
      ActivityType.challengeCreated ||
      ActivityType.challengeJoined => (Icons.emoji_events_rounded, p.mood),
      ActivityType.nudge => (Icons.waving_hand_rounded, p.sleep),
      ActivityType.memberJoined => (Icons.person_add_alt_1_rounded, p.green),
      ActivityType.circleCreated ||
      ActivityType.other => (Icons.groups_rounded, p.green),
    };

/// Ikon & warna jenis tantangan.
(IconData, Color) metricVisual(ChallengeMetric metric, AppPalette p) =>
    switch (metric) {
      ChallengeMetric.steps => (Icons.directions_walk_rounded, p.steps),
      ChallengeMetric.water => (Icons.water_drop_rounded, p.water),
    };

/// Nilai + satuan, mis. "8.000 langkah" atau "2.000 ml".
String metricAmount(ChallengeMetric metric, int value) =>
    '${thousands(value)} ${metric.unit}';

/// Nama tingkat mood 1–5 (sama dengan Beranda).
const _moodNames = ['Buruk', 'Kurang', 'Biasa', 'Baik', 'Sangat baik'];

/// Ringkasan data hari ini yang dibagikan anggota: (ikon, warna teks, teks).
/// Metrik yang tidak dibagikan tidak muncul sama sekali.
List<(IconData, Color, String)> memberStats(MemberToday t, AppPalette p) => [
  if (t.score != null) (Icons.spa_rounded, p.greenText, 'Skor ${t.score}'),
  if (t.steps != null)
    (
      Icons.directions_walk_rounded,
      p.stepsText,
      '${thousands(t.steps!)} langkah',
    ),
  if (t.waterMl != null)
    (Icons.water_drop_rounded, p.waterText, '${thousands(t.waterMl!)} ml air'),
  if (t.sleepMinutes != null)
    (
      Icons.bedtime_rounded,
      p.sleepText,
      'Tidur ${sleepDuration(t.sleepMinutes!)}',
    ),
  if (t.mood != null && t.mood! >= 1 && t.mood! <= 5)
    (Icons.mood_rounded, p.moodText, 'Mood ${_moodNames[t.mood! - 1]}'),
  if (t.medication != null)
    (
      Icons.medication_rounded,
      p.medText,
      t.medication!.total == 0
          ? 'Tidak ada jadwal obat'
          : 'Obat ${t.medication!.taken}/${t.medication!.total}',
    ),
];

/// "Baru saja", "5 mnt lalu", "2 jam lalu", "Kemarin", "3 hari lalu".
String timeAgo(DateTime time, {DateTime? now}) {
  final diff = (now ?? DateTime.now()).difference(time);
  if (diff.inMinutes < 1) return 'Baru saja';
  if (diff.inMinutes < 60) return '${diff.inMinutes} mnt lalu';
  if (diff.inHours < 24) return '${diff.inHours} jam lalu';
  if (diff.inDays == 1) return 'Kemarin';
  return '${diff.inDays} hari lalu';
}

/// Pill kecil berisi teks (mis. "Pemilik", "Kamu", "Berjalan").
class InfoPill extends StatelessWidget {
  const InfoPill(this.label, {super.key, this.icon, this.strong = false});

  final String label;
  final IconData? icon;

  /// true = pill lime (sorotan), false = pill hijau muda.
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final fg = strong ? p.onLime : p.onSelectedPill;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: ShapeDecoration(
        color: strong ? p.lime : p.selectedPill,
        shape: const StadiumBorder(),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 16, color: fg),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelMedium
                  ?.copyWith(color: fg),
            ),
          ),
        ],
      ),
    );
  }
}
