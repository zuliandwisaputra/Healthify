import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../app/router.dart';
import '../../core/date_utils.dart';
import '../../core/load_state.dart';
import '../../models/daily_log.dart';
import '../../providers/health_provider.dart';
import '../../widgets/score_ring.dart';
import '../../widgets/state_views.dart';

/// S6 Riwayat & Detail Metrik: catatan 30 hari terakhir, bisa diedit & dihapus.
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  @override
  void initState() {
    super.initState();
    // CRUD Read: muat riwayat saat layar dibuka.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => context.read<HealthProvider>().loadHistory(),
    );
  }

  /// Edit: buka tab Catat pada tanggal tersebut.
  Future<void> _edit(DailyLog log) async {
    await context.read<HealthProvider>().selectDate(log.date);
    if (mounted) context.go(AppRoutes.log);
  }

  Future<void> _delete(DailyLog log) async {
    final label = dayLabel(log.date);
    final ok = await confirmDestructive(
      context,
      title: 'Hapus catatan $label?',
      message: 'Semua catatan pada tanggal ini akan dihapus permanen.',
      confirmLabel: 'Hapus catatan',
    );
    if (!ok || !mounted) return;
    final health = context.read<HealthProvider>();
    final deleted = await health.deleteLog(log.date);
    if (!mounted) return;
    showMessage(
      context,
      deleted
          ? 'Catatan $label dihapus.'
          : health.errorMessage ?? 'Gagal menghapus.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final health = context.watch<HealthProvider>();
    final logs = health.history.where((l) => l.hasData).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Riwayat catatan')),
      body: switch (health.historyState) {
        LoadState.error => ErrorView(
          message: health.errorMessage ?? 'Terjadi kesalahan.',
          onRetry: health.loadHistory,
        ),
        LoadState.idle || LoadState.loading when logs.isEmpty =>
          const LoadingView(message: 'Memuat riwayat…'),
        _ when logs.isEmpty => EmptyView(
          icon: Icons.history_rounded,
          title: 'Belum ada riwayat',
          message:
              'Catatan harianmu dalam 30 hari terakhir akan muncul di sini.',
          action: FilledButton.icon(
            onPressed: () => context.go(AppRoutes.log),
            icon: const Icon(Icons.edit_note_rounded),
            label: const Text('Mulai mencatat'),
          ),
        ),
        _ => RefreshIndicator(
          onRefresh: health.loadHistory,
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            itemCount: logs.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, i) => _HistoryTile(
              log: logs[i],
              onEdit: () => _edit(logs[i]),
              onDelete: () => _delete(logs[i]),
            ),
          ),
        ),
      },
    );
  }
}

class _HistoryTile extends StatelessWidget {
  const _HistoryTile({
    required this.log,
    required this.onEdit,
    required this.onDelete,
  });

  final DailyLog log;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final score = log.healthScore;
    final details = [
      '${thousands(log.steps)} langkah',
      '${thousands(log.waterMl)} ml air',
      if (log.sleepMinutes != null) 'tidur ${sleepDuration(log.sleepMinutes!)}',
      if (log.mood != null) 'mood ${log.mood}/5',
    ];

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onEdit,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
          child: Row(
            children: [
              ProgressRing(
                value: (score ?? 0) / 100,
                color: scoreColor(context, score ?? 0),
                size: 52,
                strokeWidth: 6,
                child: Text(
                  score == null ? '–' : '$score',
                  style: theme.textTheme.titleMedium,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      dayLabel(log.date),
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      details.join(' · '),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'Pilihan ${dayLabel(log.date)}',
                onSelected: (v) => v == 'edit' ? onEdit() : onDelete(),
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'edit', child: Text('Edit')),
                  PopupMenuItem(value: 'delete', child: Text('Hapus')),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
