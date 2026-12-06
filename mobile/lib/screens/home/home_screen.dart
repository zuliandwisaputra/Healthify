import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/date_utils.dart';
import '../../core/health_score.dart';
import '../../core/load_state.dart';
import '../../models/daily_log.dart';
import '../../models/fasting_mode.dart';
import '../../models/medication.dart';
import '../../providers/auth_provider.dart';
import '../../providers/health_provider.dart';
import '../../providers/medication_provider.dart';
import '../../providers/notification_provider.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/surface.dart';
import '../../widgets/score_ring.dart';
import '../../widgets/state_views.dart';
import '../../widgets/user_avatar.dart';
import '../../widgets/week_chart.dart';

/// Ikon & nama tingkat mood 1–5 (dipakai Beranda dan Catat).
const moodLevels = [
  (Icons.sentiment_very_dissatisfied_rounded, 'Buruk'),
  (Icons.sentiment_dissatisfied_rounded, 'Kurang'),
  (Icons.sentiment_neutral_rounded, 'Biasa'),
  (Icons.sentiment_satisfied_rounded, 'Baik'),
  (Icons.sentiment_very_satisfied_rounded, 'Sangat baik'),
];

/// Durasi ringkas, mis. 7j 20m.
String shortDuration(int minutes) {
  final h = minutes ~/ 60, m = minutes % 60;
  if (h == 0) return '${m}m';
  return m == 0 ? '${h}j' : '${h}j ${m}m';
}

/// S4 Beranda: header hijau berisi sapaan & Skor Sehat, lalu obat
/// berikutnya (menumpang header) dan kotak aktivitas.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  Future<void> _refresh(BuildContext context) async {
    final health = context.read<HealthProvider>();
    await Future.wait([
      health.flushSteps().then((_) => health.loadToday()),
      health.loadHistory(),
      context.read<MedicationProvider>().load(),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    // Provider: sapaan hanya rebuild jika nama/foto user berubah.
    final (
      firstName,
      fullName,
      avatarUrl,
    ) = context.select<AuthProvider, (String?, String, String?)>(
      (auth) =>
          (auth.user?.firstName, auth.user?.name ?? '', auth.user?.avatarUrl),
    );
    final health = context.watch<HealthProvider>();
    final hasDoses = context.select<MedicationProvider, bool>(
      (m) => m.todayDoses.isNotEmpty,
    );
    // Badge lonceng: hanya rebuild jika jumlah belum dibaca berubah.
    final unread = context.select<NotificationProvider, int>(
      (n) => n.unreadCount,
    );
    final today = DateFormat('EEEE, d MMMM', 'id').format(DateTime.now());
    const overlap = 22.0;

    return AppPage(
      headerStatusBar: true,
      body: switch (health.todayState) {
        LoadState.error when health.todayLog == null => SafeArea(
          child: ErrorView(
            message: health.errorMessage ?? 'Terjadi kesalahan.',
            onRetry: () => _refresh(context),
          ),
        ),
        LoadState.idle || LoadState.loading when health.todayLog == null =>
          const LoadingView(message: 'Memuat catatan hari ini…'),
        _ => RefreshIndicator(
          onRefresh: () => _refresh(context),
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              LeafHeader(
                overlap: hasDoses ? overlap : 0,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    HeaderBar(
                      leading: UserAvatar(
                        name: fullName,
                        imageUrl: avatarUrl,
                        size: 48,
                        semanticLabel: 'Buka profil',
                        onTap: () => context.go(AppRoutes.profile),
                      ),
                      eyebrow: today,
                      title: firstName == null ? 'Halo!' : 'Halo, $firstName!',
                      actions: [
                        HeaderButton(
                          icon: unread > 0
                              ? Icons.notifications_rounded
                              : Icons.notifications_none_rounded,
                          tooltip: unread > 0
                              ? 'Kotak notifikasi, $unread belum dibaca'
                              : 'Kotak notifikasi',
                          badgeCount: unread,
                          onPressed: () =>
                              context.goNamed(AppRoutes.notificationsName),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    _ScoreHeader(score: health.todayScore),
                  ],
                ),
              ),
              OverlapUp(
                by: hasDoses ? overlap : 0,
                child: Padding(
                  padding: bodyPadding(context).copyWith(top: hasDoses ? 0 : 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const _NextDoseCard(),
                      SectionHeader(
                        'Aktivitas',
                        trailing: TextButton(
                          onPressed: () =>
                              context.goNamed(AppRoutes.historyName),
                          child: const Text('Riwayat'),
                        ),
                      ),
                      _MetricGrid(health: health),
                      const SectionHeader('7 hari terakhir'),
                      WeekChartCard(
                        days: health.lastSevenDays,
                        stepGoal: health.goals.steps,
                        historyFailed: health.historyState == LoadState.error,
                      ),
                      const SizedBox(height: 12),
                      CardList(
                        children: [
                          ListRow(
                            leading: TintIcon(
                              icon: Icons.emergency_rounded,
                              color: AppPalette.of(context).med,
                            ),
                            title: 'Kartu Darurat',
                            subtitle: 'Bisa dibuka tanpa internet',
                            onTap: () =>
                                context.goNamed(AppRoutes.emergencyName),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      },
    );
  }
}

/// Ring Skor Sehat + label + ringkasan berapa metrik yang sudah dicatat.
class _ScoreHeader extends StatelessWidget {
  const _ScoreHeader({required this.score});

  final HealthScore score;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    final recorded = [
      score.steps > 0,
      score.water > 0,
      score.sleep > 0,
      score.mood > 0,
    ].where((v) => v).length;

    return Row(
      children: [
        ScoreRing(score: score.total, label: score.label),
        const SizedBox(width: 18),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Skor Sehat hari ini',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: p.onHeader2,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                score.label,
                style: theme.textTheme.headlineMedium?.copyWith(
                  color: p.onHeader,
                ),
              ),
              const SizedBox(height: 10),
              // Pill lime: berapa dari 4 kebiasaan yang sudah dicatat.
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: p.lime,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.check_circle_rounded, size: 16, color: p.onLime),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        '$recorded dari 4 tercatat',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: p.onLime,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _NextDoseCard extends StatelessWidget {
  const _NextDoseCard();

  @override
  Widget build(BuildContext context) {
    final meds = context.watch<MedicationProvider>();
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    final next = meds.nextDose;

    // Tidak ada jadwal obat → kartu disembunyikan (layar tetap ringkas).
    if (meds.todayDoses.isEmpty) return const SizedBox.shrink();

    final Widget content;
    if (next == null) {
      content = Row(
        children: [
          TintIcon(icon: Icons.check_rounded, color: p.green),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Semua obat hari ini sudah ditandai.',
              style: theme.textTheme.titleMedium,
            ),
          ),
        ],
      );
    } else {
      final overdue = meds.isOverdue(next);
      final time = DateFormat.Hm().format(next.scheduledAt);
      content = Row(
        children: [
          TintIcon(icon: Icons.medication_rounded, color: p.med),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${next.medicationName}'
                  '${next.dosage == null ? '' : ' ${next.dosage}'}',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  overdue ? '$time · sudah lewat' : 'Jadwal $time',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: overdue ? theme.colorScheme.error : p.label2,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: p.button,
              foregroundColor: p.onButton,
              minimumSize: const Size(48, 48),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              textStyle: theme.textTheme.titleSmall,
            ),
            onPressed: () async {
              final ok = await context.read<MedicationProvider>().markDose(
                next,
                DoseStatus.taken,
              );
              if (context.mounted && ok) {
                showMessage(
                  context,
                  '${next.medicationName} ditandai diminum.',
                );
              }
            },
            icon: const Icon(Icons.check_rounded, size: 20),
            label: const Text('Diminum'),
          ),
        ],
      );
    }

    return AppCard(
      elevated: true,
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      onTap: () => context.go(AppRoutes.medication),
      child: content,
    );
  }
}

/// Kotak metrik 2 kolom. Tinggi mengikuti isi (aman saat
/// font sistem diperbesar — skill flutter-fix-layout-issues).
class _MetricGrid extends StatelessWidget {
  const _MetricGrid({required this.health});

  final HealthProvider health;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final log = health.todayLog;
    final goals = health.goals;
    final fasting = context.select<SettingsProvider, FastingMode>(
      (s) => s.fastingMode,
    );
    void openLog() => context.go(AppRoutes.log);

    final steps = log?.steps ?? 0;
    final water = log?.waterMl ?? 0;
    final sleep = log?.sleepMinutes;
    final mood = log?.mood;

    final tiles = [
      _MetricTile(
        icon: Icons.directions_walk_rounded,
        label: 'Langkah',
        color: p.steps,
        value: thousands(steps),
        caption: 'dari ${thousands(goals.steps)}',
        trailing: health.sensorStatus == SensorStatus.active
            ? Tooltip(
                message: 'Sensor langkah aktif',
                child: Icon(Icons.sensors_rounded, size: 18, color: p.label2),
              )
            : null,
        visual: SoftBar(value: steps / goals.steps, color: p.steps),
        onTap: openLog,
      ),
      _MetricTile(
        icon: Icons.water_drop_rounded,
        label: 'Air',
        color: p.water,
        value: thousands(water),
        unit: 'ml',
        caption: 'dari ${thousands(goals.waterMl)} ml',
        trailing: fasting.enabled
            ? Tooltip(
                message:
                    'Mode Puasa aktif: minum ${clockLabel(fasting.iftar)}–'
                    '${clockLabel(fasting.sahur)}',
                child: Icon(Icons.nightlight_round, size: 18, color: p.label2),
              )
            : null,
        visual: SoftBar(value: water / goals.waterMl, color: p.water),
        onTap: openLog,
      ),
      _MetricTile(
        icon: Icons.bedtime_rounded,
        label: 'Tidur',
        color: p.sleep,
        value: sleep == null ? '–' : shortDuration(sleep),
        caption: _sleepCaption(log),
        visual: SoftBar(value: HealthScore.sleepRatio(sleep), color: p.sleep),
        onTap: openLog,
      ),
      _MetricTile(
        icon: mood == null
            ? Icons.sentiment_satisfied_rounded
            : moodLevels[mood - 1].$1,
        label: 'Mood',
        color: p.mood,
        value: mood == null ? '–' : moodLevels[mood - 1].$2,
        caption: mood == null ? 'Belum dicatat' : 'Hari ini',
        visual: SoftBar(value: (mood ?? 0) / 5, color: p.mood),
        onTap: openLog,
      ),
    ];

    return Column(
      children: [
        for (var i = 0; i < tiles.length; i += 2) ...[
          if (i > 0) const SizedBox(height: 12),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: tiles[i]),
                const SizedBox(width: 12),
                Expanded(child: tiles[i + 1]),
              ],
            ),
          ),
        ],
      ],
    );
  }

  static String _sleepCaption(DailyLog? log) {
    if (log?.sleepMinutes == null) return 'Belum dicatat';
    if (log!.bedTime != null && log.wakeTime != null) {
      return '${log.bedTime!.replaceAll(':', '.')} – '
          '${log.wakeTime!.replaceAll(':', '.')}';
    }
    return 'Ideal 7–9 jam';
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.icon,
    required this.label,
    required this.color,
    required this.value,
    required this.caption,
    required this.onTap,
    this.unit,
    this.visual,
    this.trailing,
  });

  final IconData icon;
  final String label;
  final Color color;
  final String value;
  final String? unit;
  final String caption;
  final Widget? visual;
  final Widget? trailing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    return Semantics(
      button: true,
      label: '$label: $value${unit == null ? '' : ' $unit'}, $caption',
      excludeSemantics: true,
      child: AppCard(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TintIcon(icon: icon, color: color),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label, style: theme.textTheme.labelMedium),
                      Text.rich(
                        TextSpan(
                          text: value,
                          children: [
                            if (unit != null)
                              TextSpan(
                                text: ' $unit',
                                style: theme.textTheme.labelMedium,
                              ),
                          ],
                        ),
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                ?trailing,
              ],
            ),
            const Spacer(),
            const SizedBox(height: 12),
            ?visual,
            const SizedBox(height: 6),
            Text(
              caption,
              style: theme.textTheme.bodySmall?.copyWith(color: p.label2),
            ),
          ],
        ),
      ),
    );
  }
}
