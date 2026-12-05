import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/date_utils.dart';
import '../../core/load_state.dart';
import '../../models/challenge.dart';
import '../../models/circle.dart';
import '../../providers/circle_provider.dart';
import '../../widgets/circle_visuals.dart';
import '../../widgets/live_widgets.dart';
import '../../widgets/state_views.dart';
import '../../widgets/surface.dart';
import '../../widgets/user_avatar.dart';

/// Pesan colek siap pakai (tanpa emoji, sesuai design system).
const nudgeMessages = [
  'Ayo jalan kaki sebentar!',
  'Jangan lupa minum air, ya.',
  'Sudah minum obat hari ini?',
  'Semangat! Kamu pasti bisa.',
];

/// Pilihan "Buat circle" / "Gabung dengan kode" (dari header & detail).
Future<void> showCircleActions(BuildContext context) async {
  final route = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    // Menutupi tab bar melayang.
    useRootNavigator: true,
    useSafeArea: true,
    builder: (context) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.add_circle_outline_rounded),
              title: const Text('Buat circle baru'),
              subtitle: const Text('Kamu jadi pemilik & dapat kode undangan'),
              onTap: () => Navigator.pop(context, AppRoutes.circleNewName),
            ),
            ListTile(
              leading: const Icon(Icons.vpn_key_rounded),
              title: const Text('Gabung dengan kode'),
              subtitle: const Text('Masukkan 6 karakter dari anggota circle'),
              onTap: () => Navigator.pop(context, AppRoutes.circleJoinName),
            ),
          ],
        ),
      ),
    ),
  );
  if (route != null && context.mounted) context.pushNamed(route);
}

/// S7 Health Circle: anggota & data yang mereka bagikan hari ini, colek,
/// tantangan berjalan, dan feed aktivitas.
/// Data dimuat saat tab dibuka & lewat tarik-untuk-segarkan (realtime: Fase 5).
class CircleScreen extends StatelessWidget {
  const CircleScreen({super.key, this.selectCircleId});

  /// Circle yang langsung ditampilkan (dari notifikasi colek).
  final int? selectCircleId;

  @override
  Widget build(BuildContext context) {
    // Provider: layar ikut dibangun ulang setiap CircleProvider berubah.
    final circles = context.watch<CircleProvider>();
    final selected = circles.selectedCircle;

    final header = LeafHeader(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          HeaderBar(
            eyebrow: selected == null
                ? 'Keluarga & teman'
                : 'Health Circle · ${selected.memberCount} anggota',
            title: selected?.name ?? 'Health Circle',
            actions: [
              HeaderButton(
                icon: Icons.group_add_rounded,
                tooltip: 'Buat atau gabung circle',
                onPressed: () => showCircleActions(context),
              ),
              if (selected != null)
                HeaderButton(
                  icon: Icons.tune_rounded,
                  tooltip: 'Kelola circle',
                  onPressed: () => context.pushNamed(
                    AppRoutes.circleDetailName,
                    pathParameters: {'id': '${selected.id}'},
                  ),
                ),
            ],
          ),
          if (circles.circles.length > 1) ...[
            const SizedBox(height: 16),
            _CircleSwitcher(circles: circles, selectedId: selected?.id),
          ],
        ],
      ),
    );

    return _FocusCircle(
      circleId: selectCircleId,
      child: AppPage(
        headerStatusBar: true,
        body: switch (circles.state) {
          LoadState.error when circles.circles.isEmpty => ListView(
            padding: EdgeInsets.zero,
            children: [
              header,
              ErrorView(
                message: circles.errorMessage ?? 'Terjadi kesalahan.',
                onRetry: circles.load,
              ),
            ],
          ),
          LoadState.idle ||
          LoadState.loading when circles.circles.isEmpty => ListView(
            padding: EdgeInsets.zero,
            children: [
              header,
              const SizedBox(
                height: 160,
                child: LoadingView(message: 'Memuat circle…'),
              ),
            ],
          ),
          _ when selected == null => ListView(
            padding: EdgeInsets.only(bottom: bodyPadding(context).bottom),
            children: [header, const SizedBox(height: 24), const _NoCircle()],
          ),
          _ => RefreshIndicator(
            onRefresh: circles.load,
            child: ListView(
              padding: EdgeInsets.only(bottom: bodyPadding(context).bottom),
              children: [
                header,
                Padding(
                  padding: bodyPadding(context).copyWith(top: 4, bottom: 0),
                  child: _CircleBody(circles: circles, circleId: selected.id),
                ),
              ],
            ),
          ),
        },
      ),
    );
  }
}

/// Saat dibuka dari notifikasi colek: pilih circle pengirim & muat ulang feed.
class _FocusCircle extends StatefulWidget {
  const _FocusCircle({required this.circleId, required this.child});

  final int? circleId;
  final Widget child;

  @override
  State<_FocusCircle> createState() => _FocusCircleState();
}

class _FocusCircleState extends State<_FocusCircle> {
  @override
  void initState() {
    super.initState();
    _focus(widget.circleId);
  }

  @override
  void didUpdateWidget(_FocusCircle oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.circleId != oldWidget.circleId) _focus(widget.circleId);
  }

  void _focus(int? circleId) {
    if (circleId == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<CircleProvider>().focusCircle(circleId);
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _NoCircle extends StatelessWidget {
  const _NoCircle();

  @override
  Widget build(BuildContext context) => EmptyView(
    icon: Icons.groups_rounded,
    title: 'Belum punya circle',
    message:
        'Buat circle untuk keluarga atau teman lalu bagikan kode '
        'undangannya, atau gabung dengan kode dari mereka.',
    action: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton.icon(
          onPressed: () => context.pushNamed(AppRoutes.circleNewName),
          icon: const Icon(Icons.add_rounded),
          label: const Text('Buat circle'),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () => context.pushNamed(AppRoutes.circleJoinName),
          icon: const Icon(Icons.vpn_key_rounded),
          label: const Text('Gabung dengan kode'),
        ),
      ],
    ),
  );
}

/// Pill circle di header (bila ikut lebih dari satu circle).
class _CircleSwitcher extends StatelessWidget {
  const _CircleSwitcher({required this.circles, required this.selectedId});

  final CircleProvider circles;
  final int? selectedId;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final textStyle = Theme.of(context).textTheme.titleSmall;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: Row(
        children: [
          for (final c in circles.circles) ...[
            if (c != circles.circles.first) const SizedBox(width: 8),
            Semantics(
              selected: c.id == selectedId,
              button: true,
              child: Material(
                color: c.id == selectedId
                    ? p.lime
                    : Colors.white.withValues(alpha: 0.12),
                shape: const StadiumBorder(),
                child: InkWell(
                  customBorder: const StadiumBorder(),
                  onTap: () => circles.selectCircle(c.id),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            circleIcon(c.icon),
                            size: 20,
                            color: c.id == selectedId ? p.onLime : p.onHeader,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            c.name,
                            style: textStyle?.copyWith(
                              color: c.id == selectedId ? p.onLime : p.onHeader,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CircleBody extends StatelessWidget {
  const _CircleBody({required this.circles, required this.circleId});

  final CircleProvider circles;
  final int circleId;

  @override
  Widget build(BuildContext context) {
    final loaded = circles.detail(circleId);
    final detail = loaded.value;
    if (detail == null) {
      return loaded.state == LoadState.error
          ? ErrorView(
              message: loaded.error ?? 'Terjadi kesalahan.',
              onRetry: () => circles.loadCircle(circleId),
            )
          : const SizedBox(
              height: 160,
              child: LoadingView(message: 'Memuat anggota…'),
            );
    }

    final myId = detail.me?.userId ?? circles.userId;
    final patients = myId == null
        ? const <CaregiverLink>[]
        : detail.patientsOf(myId);
    final featured = circles.featuredChallenge(circleId);
    final feed = circles.feed(circleId);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          'Anggota hari ini',
          trailing: TextButton(
            onPressed: () => context.pushNamed(
              AppRoutes.circleDetailName,
              pathParameters: {'id': '$circleId'},
            ),
            child: const Text('Undang'),
          ),
        ),
        CardList(
          indent: 72,
          children: [
            for (final m in detail.members)
              _MemberRow(circleId: circleId, member: m),
          ],
        ),
        if (patients.isNotEmpty) ...[
          const SectionHeader('Kamu mendampingi'),
          CardList(
            children: [
              for (final link in patients)
                _PatientRow(
                  link: link,
                  member: detail.memberById(link.patientId),
                ),
            ],
          ),
        ],
        SectionHeader(
          'Tantangan',
          trailing: circles.challengesOf(circleId).length > 1
              ? TextButton(
                  onPressed: () => context.pushNamed(
                    AppRoutes.circleDetailName,
                    pathParameters: {'id': '$circleId'},
                  ),
                  child: const Text('Lihat semua'),
                )
              : null,
        ),
        if (featured != null)
          ChallengeCard(challenge: featured)
        else
          _NoChallenge(circleId: circleId),
        // WebSocket: feed bertambah sendiri saat anggota lain beraktivitas.
        SectionHeader('Aktivitas', trailing: LiveBadge(live: circles.isLive)),
        if (feed.isEmpty)
          AppCard(
            child: Text(
              'Belum ada aktivitas. Capai target langkah atau minum air, '
              'nanti muncul di sini.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          )
        else
          CardList(
            children: [
              for (final a in feed)
                LiveHighlight(
                  key: ValueKey(a.id),
                  // Item yang datang lewat WebSocket disorot & masuk perlahan.
                  trigger: circles.arrivedLive(a.id) ? a.id : null,
                  enter: true,
                  child: _ActivityRow(activity: a),
                ),
            ],
          ),
        if (circles.hasMoreFeed(circleId)) ...[
          const SizedBox(height: 8),
          TextButton(
            onPressed: circles.isLoadingMoreFeed(circleId)
                ? null
                : () => circles.loadMoreFeed(circleId),
            child: Text(
              circles.isLoadingMoreFeed(circleId)
                  ? 'Memuat…'
                  : 'Muat aktivitas sebelumnya',
            ),
          ),
        ],
      ],
    );
  }
}

/// Satu anggota: avatar, nama, data yang ia bagikan, dan tombol Colek.
class _MemberRow extends StatelessWidget {
  const _MemberRow({required this.circleId, required this.member});

  final int circleId;
  final CircleMember member;

  Future<void> _nudge(BuildContext context) async {
    final message = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      // Menutupi tab bar melayang.
      useRootNavigator: true,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (context) => _NudgeSheet(member: member),
    );
    if (message == null || !context.mounted) return;
    final circles = context.read<CircleProvider>();
    final ok = await circles.nudge(
      circleId,
      member,
      message: message.isEmpty ? null : message,
    );
    if (!context.mounted) return;
    showMessage(
      context,
      ok
          ? 'Colekan terkirim ke ${member.firstName}.'
          : circles.errorMessage ?? 'Gagal mencolek.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    final stats = memberStats(member.today, p);
    final left = member.nudgesLeft ?? 0;

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      child: Row(
        children: [
          UserAvatar(name: member.name, imageUrl: member.avatarUrl, size: 44),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(member.name, style: theme.textTheme.titleMedium),
                    if (member.isMe) const InfoPill('Kamu'),
                    if (member.role == CircleRole.owner)
                      const InfoPill('Pemilik', icon: Icons.star_rounded),
                  ],
                ),
                const SizedBox(height: 4),
                if (stats.isEmpty)
                  Text(
                    member.shared.isEmpty
                        ? 'Tidak membagikan data'
                        : 'Belum ada catatan hari ini',
                    style: theme.textTheme.bodySmall,
                  )
                else
                  Wrap(
                    spacing: 12,
                    runSpacing: 2,
                    children: [
                      for (final (icon, color, text) in stats)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(icon, size: 16, color: color),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                text,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: color,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
              ],
            ),
          ),
          if (!member.isMe) ...[
            const SizedBox(width: 8),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(48, 48),
                padding: const EdgeInsets.symmetric(horizontal: 14),
              ),
              onPressed: left > 0 ? () => _nudge(context) : null,
              child: Text(
                'Colek',
                semanticsLabel: left > 0
                    ? 'Colek ${member.firstName}'
                    : 'Colek ${member.firstName}, jatah hari ini habis',
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Pilih pesan colek. Mengembalikan pesan ('' = tanpa pesan) atau null.
class _NudgeSheet extends StatelessWidget {
  const _NudgeSheet({required this.member});

  final CircleMember member;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Colek ${member.firstName}',
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 4),
            Text(
              'Kirim semangat singkat. Sisa colek ke ${member.firstName} '
              'hari ini: ${member.nudgesLeft ?? 0}.',
              style: theme.textTheme.bodyMedium?.copyWith(color: p.label2),
            ),
            const SizedBox(height: 12),
            CardList(
              indent: 56,
              children: [
                for (final text in nudgeMessages)
                  ListRow(
                    leading: Icon(
                      Icons.chat_bubble_outline_rounded,
                      color: p.greenText,
                    ),
                    title: text,
                    chevron: false,
                    onTap: () => Navigator.pop(context, text),
                  ),
                ListRow(
                  leading: Icon(Icons.waving_hand_rounded, color: p.greenText),
                  title: 'Colek tanpa pesan',
                  chevron: false,
                  onTap: () => Navigator.pop(context, ''),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PatientRow extends StatelessWidget {
  const _PatientRow({required this.link, required this.member});

  final CaregiverLink link;
  final CircleMember? member;

  @override
  Widget build(BuildContext context) {
    final med = member?.today.medication;
    return ListRow(
      leading: UserAvatar(
        name: link.patientName,
        imageUrl: member?.avatarUrl,
        size: 44,
      ),
      title: link.patientName,
      subtitle: med == null
          ? 'Lihat status obat hari ini'
          : 'Obat hari ini: ${med.taken} dari ${med.total} diminum',
      onTap: () => context.pushNamed(
        AppRoutes.caregiverName,
        pathParameters: {'userId': '${link.patientId}'},
      ),
    );
  }
}

class _NoChallenge extends StatelessWidget {
  const _NoChallenge({required this.circleId});

  final int circleId;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              TintIcon(icon: Icons.emoji_events_rounded, color: p.mood),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Belum ada tantangan. Ajak circle jalan kaki atau minum '
                  'air bareng.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: () => context.pushNamed(
              AppRoutes.challengeNewName,
              pathParameters: {'id': '$circleId'},
            ),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Buat tantangan'),
          ),
        ],
      ),
    );
  }
}

/// Kartu ringkas tantangan (dipakai di tab Circle & detail circle).
class ChallengeCard extends StatelessWidget {
  const ChallengeCard({super.key, required this.challenge});

  final Challenge challenge;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    final c = challenge;
    final (icon, color) = metricVisual(c.metric, p);
    final progress = c.myProgress ?? 0;
    final when = switch (c.status) {
      ChallengeStatus.active =>
        'Hari ke-${c.currentDay} dari ${c.durationDays}',
      ChallengeStatus.upcoming => 'Mulai ${dayLabel(c.startDate)}',
      ChallengeStatus.finished => 'Selesai ${dayLabel(c.endDate)}',
    };

    return AppCard(
      onTap: () => context.pushNamed(
        AppRoutes.challengeName,
        pathParameters: {'challengeId': '${c.id}'},
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              TintIcon(icon: icon, color: color),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      c.title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      '${metricAmount(c.metric, c.dailyTarget)}/hari · '
                      '${c.participantCount} peserta',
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
          const SizedBox(height: 14),
          if (c.joined) ...[
            Text(
              'Progres kamu',
              style: theme.textTheme.labelMedium?.copyWith(color: p.label2),
            ),
            Text(
              '${thousands(progress)} / '
              '${metricAmount(c.metric, c.totalTarget)}',
              style: theme.textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            SoftBar(value: progress / c.totalTarget, color: color),
          ] else
            Text(
              'Kamu belum ikut. Ketuk untuk melihat peringkat & ikut.',
              style: theme.textTheme.bodyMedium,
            ),
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(Icons.calendar_today_rounded, size: 16, color: p.label2),
              const SizedBox(width: 6),
              Expanded(child: Text(when, style: theme.textTheme.bodySmall)),
              Text(
                'Peringkat',
                style: theme.textTheme.titleSmall?.copyWith(color: p.greenText),
              ),
              Icon(Icons.chevron_right_rounded, color: p.greenText),
            ],
          ),
        ],
      ),
    );
  }
}

class _ActivityRow extends StatelessWidget {
  const _ActivityRow({required this.activity});

  final CircleActivity activity;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    final (icon, color) = activityVisual(activity.type, p);
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TintIcon(icon: icon, color: color, size: 44),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(activity.message, style: theme.textTheme.bodyLarge),
                if (activity.note != null && activity.note!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      '"${activity.note}"',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: p.label2,
                      ),
                    ),
                  ),
                const SizedBox(height: 2),
                Text(
                  timeAgo(activity.createdAt),
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
