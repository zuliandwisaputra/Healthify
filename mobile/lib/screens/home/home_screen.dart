import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../app/router.dart';
import '../../core/date_utils.dart';
import '../../core/health_score.dart';
import '../../core/load_state.dart';
import '../../models/medication.dart';
import '../../providers/auth_provider.dart';
import '../../providers/health_provider.dart';
import '../../providers/medication_provider.dart';
import '../../widgets/score_ring.dart';
import '../../widgets/state_views.dart';

/// S4 Beranda: Skor Sehat hari ini, ring tiap metrik, obat berikutnya.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  Future<void> _refresh(BuildContext context) async {
    final health = context.read<HealthProvider>();
    await Future.wait([
      health.flushSteps().then((_) => health.loadToday()),
      context.read<MedicationProvider>().load(),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    // Provider: sapaan hanya rebuild jika nama user berubah.
    final firstName = context.select<AuthProvider, String?>(
      (auth) => auth.user?.firstName,
    );
    final health = context.watch<HealthProvider>();
    final today = DateFormat('EEEE, d MMMM y', 'id').format(DateTime.now());

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 72,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(firstName == null ? 'Halo!' : 'Halo, $firstName!'),
            Text(
              today,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        actions: const [
          IconButton(
            tooltip: 'Kotak notifikasi (segera hadir)',
            onPressed: null,
            icon: Icon(Icons.notifications_none_rounded),
          ),
          SizedBox(width: 8),
        ],
      ),
      body: switch (health.todayState) {
        LoadState.error when health.todayLog == null => ErrorView(
          message: health.errorMessage ?? 'Terjadi kesalahan.',
          onRetry: () => _refresh(context),
        ),
        LoadState.idle || LoadState.loading when health.todayLog == null =>
          const LoadingView(message: 'Memuat catatan hari ini…'),
        _ => RefreshIndicator(
          onRefresh: () => _refresh(context),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              _ScoreCard(score: health.todayScore),
              const SizedBox(height: 16),
              _MetricsCard(health: health),
              const SizedBox(height: 16),
              const _NextDoseCard(),
              const SizedBox(height: 16),
              const _Shortcuts(),
            ],
          ),
        ),
      },
    );
  }
}

class _ScoreCard extends StatelessWidget {
  const _ScoreCard({required this.score});

  final HealthScore score;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Text('Skor Sehat hari ini', style: theme.textTheme.titleMedium),
            const SizedBox(height: 16),
            ScoreRing(score: score.total, label: score.label),
            const SizedBox(height: 12),
            Text(score.label, style: theme.textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(
              'Dari langkah, air, tidur, mood'
              '${score.hasMedication ? ', dan obat' : ''}.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MetricsCard extends StatelessWidget {
  const _MetricsCard({required this.health});

  final HealthProvider health;

  @override
  Widget build(BuildContext context) {
    final log = health.todayLog;
    final goals = health.goals;
    final meds = context.watch<MedicationProvider>().adherence;
    void openLog() => context.go(AppRoutes.log);

    final metrics = [
      MetricRing(
        icon: Icons.directions_walk_rounded,
        label: 'Langkah',
        value: '${thousands(log?.steps ?? 0)}\n/ ${thousands(goals.steps)}',
        progress: (log?.steps ?? 0) / goals.steps,
        onTap: openLog,
      ),
      MetricRing(
        icon: Icons.water_drop_rounded,
        label: 'Air',
        value:
            '${thousands(log?.waterMl ?? 0)}\n/ ${thousands(goals.waterMl)} ml',
        progress: (log?.waterMl ?? 0) / goals.waterMl,
        onTap: openLog,
      ),
      MetricRing(
        icon: Icons.bedtime_rounded,
        label: 'Tidur',
        value: log?.sleepMinutes == null
            ? 'Belum\ndicatat'
            : sleepDuration(log!.sleepMinutes!).replaceFirst(' ', ' '),
        progress: HealthScore.sleepRatio(log?.sleepMinutes),
        onTap: openLog,
      ),
      MetricRing(
        icon: Icons.mood_rounded,
        label: 'Mood',
        value: log?.mood == null ? 'Belum\ndicatat' : '${log!.mood} / 5',
        progress: (log?.mood ?? 0) / 5,
        onTap: openLog,
      ),
      if (meds.total > 0)
        MetricRing(
          icon: Icons.medication_rounded,
          label: 'Obat',
          value: '${meds.taken} / ${meds.total}\ndosis',
          progress: meds.taken / meds.total,
          onTap: () => context.go(AppRoutes.medication),
        ),
    ];

    return SectionCard(
      title: 'Capaian hari ini',
      icon: Icons.insights_rounded,
      trailing: health.sensorStatus == SensorStatus.active
          ? Tooltip(
              message: 'Sensor langkah aktif',
              child: Icon(
                Icons.sensors_rounded,
                color: Theme.of(context).colorScheme.tertiary,
              ),
            )
          : null,
      // Wrap (bukan grid rasio tetap) agar tinggi mengikuti isi — aman saat
      // ukuran font sistem diperbesar (skill flutter-fix-layout-issues).
      child: LayoutBuilder(
        builder: (context, constraints) {
          const spacing = 8.0;
          final width = ((constraints.maxWidth - spacing * 2) / 3)
              .floorToDouble();
          return Wrap(
            spacing: spacing,
            runSpacing: spacing,
            children: [
              for (final m in metrics) SizedBox(width: width, child: m),
            ],
          );
        },
      ),
    );
  }
}

class _NextDoseCard extends StatelessWidget {
  const _NextDoseCard();

  @override
  Widget build(BuildContext context) {
    final meds = context.watch<MedicationProvider>();
    final theme = Theme.of(context);
    final next = meds.nextDose;

    final Widget content;
    if (meds.state == LoadState.loading && meds.todayDoses.isEmpty) {
      content = const LinearProgressIndicator();
    } else if (meds.todayDoses.isEmpty) {
      content = Text(
        'Tidak ada jadwal obat hari ini.',
        style: theme.textTheme.bodyMedium,
      );
    } else if (next == null) {
      content = Row(
        children: [
          Icon(Icons.check_circle_rounded, color: theme.colorScheme.tertiary),
          const SizedBox(width: 8),
          const Expanded(child: Text('Semua obat hari ini sudah ditandai.')),
        ],
      );
    } else {
      final overdue = meds.isOverdue(next);
      content = Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${next.medicationName}'
                  '${next.dosage == null ? '' : ' · ${next.dosage}'}',
                  style: theme.textTheme.titleMedium,
                ),
                Text(
                  overdue
                      ? 'Jadwal ${DateFormat.Hm().format(next.scheduledAt)} · sudah lewat'
                      : 'Jadwal ${DateFormat.Hm().format(next.scheduledAt)}',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: overdue
                        ? theme.colorScheme.error
                        : theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          FilledButton.tonal(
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
            child: const Text('Diminum'),
          ),
        ],
      );
    }

    return SectionCard(
      title: 'Obat berikutnya',
      icon: Icons.medication_rounded,
      trailing: TextButton(
        onPressed: () => context.go(AppRoutes.medication),
        child: const Text('Lihat'),
      ),
      child: content,
    );
  }
}

class _Shortcuts extends StatelessWidget {
  const _Shortcuts();

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          ListTile(
            minTileHeight: 56,
            leading: const Icon(Icons.history_rounded),
            title: const Text('Riwayat catatan'),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => context.goNamed(AppRoutes.historyName),
          ),
          const Divider(height: 1),
          ListTile(
            minTileHeight: 56,
            leading: Icon(
              Icons.emergency_rounded,
              color: Theme.of(context).colorScheme.error,
            ),
            title: const Text('Kartu Darurat'),
            subtitle: const Text('Bisa dibuka walau tanpa internet'),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => context.goNamed(AppRoutes.emergencyName),
          ),
        ],
      ),
    );
  }
}
