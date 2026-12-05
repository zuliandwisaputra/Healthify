import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/date_utils.dart';
import '../../core/load_state.dart';
import '../../models/challenge.dart';
import '../../providers/circle_provider.dart';
import '../../widgets/circle_visuals.dart';
import '../../widgets/live_widgets.dart';
import '../../widgets/state_views.dart';
import '../../widgets/surface.dart';
import '../../widgets/user_avatar.dart';

/// S9 Tantangan: info, progres saya, ikut/keluar, dan leaderboard
/// (total langkah/air selama tantangan + jumlah hari target tercapai).
class ChallengeScreen extends StatefulWidget {
  const ChallengeScreen({super.key, required this.challengeId});

  final int challengeId;

  @override
  State<ChallengeScreen> createState() => _ChallengeScreenState();
}

class _ChallengeScreenState extends State<ChallengeScreen> {
  late final CircleProvider _circles;

  @override
  void initState() {
    super.initState();
    _circles = context.read<CircleProvider>();
    // WebSocket: dengarkan channel challenge.{id} selama layar terbuka.
    _circles.watchChallenge(widget.challengeId);
    // CRUD Read: leaderboard terbaru setiap layar dibuka.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _circles.loadLeaderboard(widget.challengeId),
    );
  }

  @override
  void dispose() {
    // WebSocket: layar ditutup → channel ditinggalkan (unsubscribe).
    _circles.unwatchChallenge(widget.challengeId);
    super.dispose();
  }

  Future<void> _delete(Challenge c) async {
    final ok = await confirmDestructive(
      context,
      title: 'Hapus "${c.title}"?',
      message: 'Tantangan dan peringkatnya dihapus untuk semua peserta.',
      confirmLabel: 'Hapus tantangan',
    );
    if (!ok || !mounted) return;
    final circles = context.read<CircleProvider>();
    final done = await circles.deleteChallenge(c);
    if (!mounted) return;
    if (!done) {
      showMessage(context, circles.errorMessage ?? 'Gagal menghapus.');
      return;
    }
    showMessage(context, 'Tantangan dihapus.');
    context.pop();
  }

  Future<void> _toggleJoin(Challenge c) async {
    final circles = context.read<CircleProvider>();
    final ok = c.joined
        ? await circles.leaveChallenge(c)
        : await circles.joinChallenge(c);
    if (!mounted) return;
    showMessage(
      context,
      ok
          ? (c.joined
                ? 'Kamu keluar dari tantangan.'
                : 'Kamu ikut tantangan. Semangat!')
          : circles.errorMessage ?? 'Gagal menyimpan.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final circles = context.watch<CircleProvider>();
    final board = circles.leaderboard(widget.challengeId);
    final challenge =
        board.value?.challenge ?? circles.challengeById(widget.challengeId);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Tantangan'),
        actions: [
          if (challenge?.canEdit ?? false)
            IconButton(
              tooltip: 'Ubah tantangan',
              icon: const Icon(Icons.edit_rounded),
              onPressed: () => context.pushNamed(
                AppRoutes.challengeEditName,
                pathParameters: {'challengeId': '${widget.challengeId}'},
              ),
            ),
          if (challenge?.canDelete ?? false)
            IconButton(
              tooltip: 'Hapus tantangan',
              icon: const Icon(Icons.delete_outline_rounded),
              onPressed: () => _delete(challenge!),
            ),
        ],
      ),
      body: challenge == null
          ? (board.state == LoadState.error
                ? ErrorView(
                    message: board.error ?? 'Terjadi kesalahan.',
                    onRetry: () => circles.loadLeaderboard(widget.challengeId),
                  )
                : const LoadingView(message: 'Memuat tantangan…'))
          : RefreshIndicator(
              onRefresh: () => circles.loadLeaderboard(widget.challengeId),
              child: ListView(
                padding: pagePadding(context, hasAppBar: true),
                children: [
                  _InfoCard(challenge: challenge),
                  if (challenge.joined) ...[
                    const SizedBox(height: 12),
                    _MyProgress(
                      challenge: challenge,
                      entry: board.value?.entries
                          .where((e) => e.isMe)
                          .firstOrNull,
                    ),
                  ],
                  if (challenge.status != ChallengeStatus.finished) ...[
                    const SizedBox(height: 16),
                    challenge.joined
                        ? OutlinedButton.icon(
                            onPressed: circles.isBusy
                                ? null
                                : () => _toggleJoin(challenge),
                            icon: const Icon(Icons.logout_rounded),
                            label: const Text('Keluar dari tantangan'),
                          )
                        : FilledButton.icon(
                            onPressed: circles.isBusy
                                ? null
                                : () => _toggleJoin(challenge),
                            icon: const Icon(Icons.flag_rounded),
                            label: const Text('Ikut tantangan'),
                          ),
                  ],
                  SectionHeader(
                    'Peringkat',
                    trailing: LiveBadge(live: circles.isLive),
                  ),
                  _Leaderboard(
                    challenge: challenge,
                    board: board,
                    changed: circles.leaderboardChanges(widget.challengeId),
                    revision: circles.leaderboardRevision(widget.challengeId),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Progres dihitung dari ${challenge.metric == ChallengeMetric.steps ? 'langkah' : 'air minum'} '
                    'yang dicatat setiap hari selama tantangan. '
                    '${circles.isLive ? 'Peringkat berubah langsung saat peserta mencatat.' : 'Tarik ke bawah untuk memperbarui.'}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.challenge});

  final Challenge challenge;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    final c = challenge;
    final (icon, color) = metricVisual(c.metric, p);
    final format = DateFormat('d MMM yyyy', 'id');
    final when = switch (c.status) {
      ChallengeStatus.active =>
        'Hari ke-${c.currentDay} dari ${c.durationDays}',
      ChallengeStatus.upcoming => 'Dimulai ${dayLabel(c.startDate)}',
      ChallengeStatus.finished => 'Sudah selesai',
    };

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TintIcon(icon: icon, color: color, size: 52),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(c.title, style: theme.textTheme.titleLarge),
                    Text(
                      '${c.circleName} · dibuat ${c.creatorName}',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              InfoPill(
                c.status.label,
                strong: c.status == ChallengeStatus.active,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 24,
            runSpacing: 12,
            children: [
              _Fact(
                label: 'Target harian',
                value: metricAmount(c.metric, c.dailyTarget),
              ),
              _Fact(label: 'Durasi', value: '${c.durationDays} hari'),
              _Fact(label: 'Peserta', value: '${c.participantCount} orang'),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Icon(Icons.calendar_today_rounded, size: 16, color: p.label2),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '${format.format(c.startDate)} – ${format.format(c.endDate)}'
                  ' · $when',
                  style: theme.textTheme.bodySmall,
                ),
              ),
            ],
          ),
          if (c.status == ChallengeStatus.active) ...[
            const SizedBox(height: 8),
            Semantics(
              label: 'Hari ke-${c.currentDay} dari ${c.durationDays}',
              excludeSemantics: true,
              child: SoftBar(
                value: c.currentDay / c.durationDays,
                color: p.green,
                height: 6,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.labelMedium?.copyWith(
            color: AppPalette.of(context).label2,
          ),
        ),
        Text(value, style: theme.textTheme.titleMedium),
      ],
    );
  }
}

/// Hari yang sudah berjalan (untuk "x/y hari target tercapai").
int _daysSoFar(Challenge c) => switch (c.status) {
  ChallengeStatus.upcoming => 0,
  ChallengeStatus.active => c.currentDay,
  ChallengeStatus.finished => c.durationDays,
};

class _MyProgress extends StatelessWidget {
  const _MyProgress({required this.challenge, required this.entry});

  final Challenge challenge;
  final LeaderboardEntry? entry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    final c = challenge;
    final progress = entry?.totalProgress ?? c.myProgress ?? 0;
    final color = metricVisual(c.metric, p).$2;
    return AppCard(
      color: p.selectedPill,
      borderColor: p.selectedPill,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Progres kamu',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: p.onSelectedPill,
                  ),
                ),
              ),
              if (entry != null)
                InfoPill('Peringkat ${entry!.rank}', strong: true),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '${thousands(progress)} / ${metricAmount(c.metric, c.totalTarget)}',
            style: theme.textTheme.headlineSmall?.copyWith(
              color: p.onSelectedPill,
            ),
          ),
          const SizedBox(height: 8),
          SoftBar(
            value: progress / c.totalTarget,
            color: color,
            trackColor: p.card,
          ),
          if (entry != null && c.status != ChallengeStatus.upcoming) ...[
            const SizedBox(height: 8),
            Text(
              '${entry!.daysMet}/${_daysSoFar(c)} hari target tercapai',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: p.onSelectedPill,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Leaderboard extends StatelessWidget {
  const _Leaderboard({
    required this.challenge,
    required this.board,
    required this.changed,
    required this.revision,
  });

  final Challenge challenge;
  final Loadable<Leaderboard> board;

  /// Peserta yang baru berubah lewat WebSocket & nomor pembaruannya.
  final Set<int> changed;
  final int revision;

  @override
  Widget build(BuildContext context) {
    final entries = board.value?.entries;
    if (entries == null) {
      return board.state == LoadState.error
          ? AppCard(child: Text(board.error ?? 'Gagal memuat peringkat.'))
          : const SizedBox(height: 120, child: LoadingView());
    }
    if (entries.isEmpty) {
      return const AppCard(
        child: Text('Belum ada peserta. Jadilah yang pertama!'),
      );
    }
    return CardList(
      indent: 16,
      children: [
        for (final e in entries)
          LiveHighlight(
            // Kunci per peserta agar sorotan ikut baris saat urutan berubah.
            key: ValueKey(e.userId),
            trigger: changed.contains(e.userId) ? revision : null,
            child: _RankRow(challenge: challenge, entry: e),
          ),
      ],
    );
  }
}

class _RankRow extends StatelessWidget {
  const _RankRow({required this.challenge, required this.entry});

  final Challenge challenge;
  final LeaderboardEntry entry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    final c = challenge;
    final color = metricVisual(c.metric, p).$2;
    final top = entry.rank == 1 && entry.totalProgress > 0;
    final days = c.status == ChallengeStatus.upcoming
        ? 'Belum dimulai'
        : '${entry.daysMet}/${_daysSoFar(c)} hari target tercapai';

    return Semantics(
      label:
          'Peringkat ${entry.rank}, ${entry.name}${entry.isMe ? ' (kamu)' : ''}, '
          '${metricAmount(c.metric, entry.totalProgress)}, $days',
      excludeSemantics: true,
      child: Container(
        color: entry.isMe ? p.tint(p.green) : null,
        padding: const EdgeInsets.fromLTRB(12, 12, 16, 12),
        child: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              alignment: Alignment.center,
              decoration: ShapeDecoration(
                color: top ? p.lime : p.fill,
                shape: const CircleBorder(),
              ),
              child: Text(
                '${entry.rank}',
                style: theme.textTheme.titleSmall?.copyWith(
                  color: top ? p.onLime : p.label,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(width: 10),
            UserAvatar(name: entry.name, imageUrl: entry.avatarUrl, size: 40),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          entry.isMe ? '${entry.name} (kamu)' : entry.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  SoftBar(
                    value: entry.totalProgress / c.totalTarget,
                    color: color,
                    height: 6,
                  ),
                  const SizedBox(height: 4),
                  Text(days, style: theme.textTheme.bodySmall),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  thousands(entry.totalProgress),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(c.metric.unit, style: theme.textTheme.bodySmall),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
