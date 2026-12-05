import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/load_state.dart';
import '../../models/challenge.dart';
import '../../models/circle.dart';
import '../../providers/circle_provider.dart';
import '../../widgets/circle_visuals.dart';
import '../../widgets/state_views.dart';
import '../../widgets/surface.dart';
import '../../widgets/user_avatar.dart';

/// S8 Detail circle: kode undangan, anggota, pendamping obat, daftar
/// tantangan, privasi berbagi, serta keluar/hapus circle.
class CircleDetailScreen extends StatefulWidget {
  const CircleDetailScreen({super.key, required this.circleId});

  final int circleId;

  @override
  State<CircleDetailScreen> createState() => _CircleDetailScreenState();
}

class _CircleDetailScreenState extends State<CircleDetailScreen> {
  @override
  void initState() {
    super.initState();
    final circles = context.read<CircleProvider>();
    // CRUD Read: muat ulang agar anggota & kode undangan terbaru.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      circles.loadCircle(widget.circleId);
      circles.loadSharedMetrics();
    });
  }

  @override
  Widget build(BuildContext context) {
    final circles = context.watch<CircleProvider>();
    final loaded = circles.detail(widget.circleId);
    final detail = loaded.value;

    return Scaffold(
      appBar: AppBar(
        title: Text(detail?.name ?? 'Detail circle'),
        actions: [
          if (detail?.isOwner ?? false)
            IconButton(
              tooltip: 'Ubah nama & ikon',
              icon: const Icon(Icons.edit_rounded),
              onPressed: () => context.pushNamed(
                AppRoutes.circleEditName,
                pathParameters: {'id': '${widget.circleId}'},
              ),
            ),
        ],
      ),
      body: detail == null
          ? (loaded.state == LoadState.error
                ? ErrorView(
                    message: loaded.error ?? 'Terjadi kesalahan.',
                    onRetry: () => circles.loadCircle(widget.circleId),
                  )
                : const LoadingView(message: 'Memuat circle…'))
          : RefreshIndicator(
              onRefresh: () => circles.loadCircle(widget.circleId),
              child: ListView(
                padding: pagePadding(context, hasAppBar: true),
                children: [
                  _InviteCard(circle: detail),
                  const SectionHeader('Anggota'),
                  CardList(
                    children: [
                      for (final m in detail.members)
                        _MemberTile(circle: detail, member: m),
                    ],
                  ),
                  _CaregiverSection(circle: detail, myId: detail.me?.userId),
                  _ChallengeSection(
                    circleId: detail.id,
                    challenges: circles.challengesOf(detail.id),
                  ),
                  const _PrivacySection(),
                  const SizedBox(height: 24),
                  _DangerZone(circle: detail),
                ],
              ),
            ),
    );
  }
}

class _InviteCard extends StatelessWidget {
  const _InviteCard({required this.circle});

  final CircleDetail circle;

  Future<void> _copy(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: circle.inviteCode));
    if (context.mounted) {
      showMessage(context, 'Kode ${circle.inviteCode} disalin.');
    }
  }

  Future<void> _regenerate(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Buat kode baru?'),
        content: const Text(
          'Kode lama tidak bisa dipakai lagi. Anggota yang sudah bergabung '
          'tetap di circle.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Buat kode baru'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final circles = context.read<CircleProvider>();
    final done = await circles.regenerateInviteCode(circle.id);
    if (!context.mounted) return;
    showMessage(
      context,
      done
          ? 'Kode baru: ${circles.detail(circle.id).value?.inviteCode}'
          : circles.errorMessage ?? 'Gagal membuat kode baru.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              TintIcon(icon: circleIcon(circle.icon), color: p.green),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      circle.name,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      '${circle.memberCount} anggota',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            'Kode undangan',
            style: theme.textTheme.labelMedium?.copyWith(color: p.label2),
          ),
          const SizedBox(height: 4),
          Semantics(
            label: 'Kode undangan ${circle.inviteCode.split('').join(' ')}',
            excludeSemantics: true,
            child: Text(
              circle.inviteCode,
              style: theme.textTheme.displaySmall?.copyWith(
                letterSpacing: 6,
                color: p.greenText,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Bagikan kode ini ke keluarga/teman. Mereka memasukkannya di '
            '"Gabung dengan kode".',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: () => _copy(context),
                icon: const Icon(Icons.copy_rounded),
                label: const Text('Salin kode'),
              ),
              if (circle.isOwner)
                TextButton.icon(
                  onPressed: () => _regenerate(context),
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Buat kode baru'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MemberTile extends StatelessWidget {
  const _MemberTile({required this.circle, required this.member});

  final CircleDetail circle;
  final CircleMember member;

  Future<void> _remove(BuildContext context) async {
    final ok = await confirmDestructive(
      context,
      title: 'Keluarkan ${member.name}?',
      message:
          '${member.firstName} tidak lagi melihat data circle ini. Pendamping '
          'dan keikutsertaan tantangannya di circle ini ikut dihapus.',
      confirmLabel: 'Keluarkan',
    );
    if (!ok || !context.mounted) return;
    final circles = context.read<CircleProvider>();
    final done = await circles.removeMember(circle.id, member.userId);
    if (!context.mounted) return;
    showMessage(
      context,
      done
          ? '${member.name} dikeluarkan.'
          : circles.errorMessage ?? 'Gagal mengeluarkan anggota.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final role = member.role == CircleRole.owner ? 'Pemilik' : 'Anggota';
    return ListRow(
      leading: UserAvatar(
        name: member.name,
        imageUrl: member.avatarUrl,
        size: 44,
      ),
      title: member.name,
      subtitle: member.isMe ? '$role · Kamu' : role,
      trailing: circle.isOwner && !member.isMe
          ? IconButton(
              tooltip: 'Keluarkan ${member.name}',
              icon: const Icon(Icons.person_remove_rounded),
              onPressed: () => _remove(context),
            )
          : null,
    );
  }
}

class _CaregiverSection extends StatelessWidget {
  const _CaregiverSection({required this.circle, required this.myId});

  final CircleDetail circle;
  final int? myId;

  bool _canRemove(CaregiverLink link) =>
      circle.isOwner || link.patientId == myId || link.caregiverId == myId;

  Future<void> _assign(BuildContext context) async {
    final result = await showModalBottomSheet<({int caregiver, int patient})>(
      context: context,
      showDragHandle: true,
      // Menutupi tab bar melayang.
      useRootNavigator: true,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (context) => _CaregiverSheet(circle: circle, myId: myId),
    );
    if (result == null || !context.mounted) return;
    final circles = context.read<CircleProvider>();
    final ok = await circles.assignCaregiver(
      circle.id,
      caregiverId: result.caregiver,
      patientId: result.patient,
    );
    if (!context.mounted) return;
    showMessage(
      context,
      ok
          ? 'Pendamping disimpan.'
          : circles.errorMessage ?? 'Gagal menyimpan pendamping.',
    );
  }

  Future<void> _remove(BuildContext context, CaregiverLink link) async {
    final ok = await confirmDestructive(
      context,
      title: 'Cabut pendamping?',
      message:
          '${link.caregiverName} tidak lagi bisa melihat status obat '
          '${link.patientName}.',
      confirmLabel: 'Cabut',
    );
    if (!ok || !context.mounted) return;
    final circles = context.read<CircleProvider>();
    final done = await circles.removeCaregiver(circle.id, link);
    if (!context.mounted) return;
    showMessage(
      context,
      done
          ? 'Pendamping dicabut.'
          : circles.errorMessage ?? 'Gagal mencabut pendamping.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    final canAssign = circle.members.length > 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          'Pendamping obat',
          trailing: canAssign
              ? TextButton.icon(
                  onPressed: () => _assign(context),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Atur'),
                )
              : null,
        ),
        if (circle.caregivers.isEmpty)
          AppCard(
            child: Text(
              circle.isOwner
                  ? 'Pendamping bisa melihat status obat harian orang yang '
                        'didampingi. Atur siapa mendampingi siapa.'
                  : 'Pendamping bisa melihat status obat harianmu. Pilih '
                        'anggota yang ingin kamu jadikan pendamping.',
              style: theme.textTheme.bodyMedium,
            ),
          )
        else
          CardList(
            children: [
              for (final link in circle.caregivers)
                ListRow(
                  leading: TintIcon(
                    icon: Icons.health_and_safety_rounded,
                    color: p.med,
                  ),
                  title: link.patientName,
                  subtitle: 'Didampingi ${link.caregiverName}',
                  onTap: link.caregiverId == myId
                      ? () => context.pushNamed(
                          AppRoutes.caregiverName,
                          pathParameters: {'userId': '${link.patientId}'},
                        )
                      : null,
                  trailing: _canRemove(link)
                      ? IconButton(
                          tooltip:
                              'Cabut ${link.caregiverName} sebagai pendamping '
                              '${link.patientName}',
                          icon: const Icon(Icons.link_off_rounded),
                          onPressed: () => _remove(context, link),
                        )
                      : null,
                ),
            ],
          ),
      ],
    );
  }
}

/// Pilih pendamping & yang didampingi. Bukan pemilik → yang didampingi
/// selalu diri sendiri (keputusan 2A).
class _CaregiverSheet extends StatefulWidget {
  const _CaregiverSheet({required this.circle, required this.myId});

  final CircleDetail circle;
  final int? myId;

  @override
  State<_CaregiverSheet> createState() => _CaregiverSheetState();
}

class _CaregiverSheetState extends State<_CaregiverSheet> {
  int? _patient;
  int? _caregiver;

  @override
  void initState() {
    super.initState();
    _patient = widget.circle.isOwner ? null : widget.myId;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final members = widget.circle.members;
    final options = [
      for (final m in members)
        if (m.userId != _patient) m,
    ];
    final valid =
        _patient != null && _caregiver != null && _patient != _caregiver;

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          16,
          0,
          16,
          16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Atur pendamping obat', style: theme.textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(
              'Pendamping melihat jadwal & status obat hari ini milik orang '
              'yang didampingi.',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 16),
            if (widget.circle.isOwner)
              DropdownButtonFormField<int>(
                initialValue: _patient,
                decoration: const InputDecoration(labelText: 'Yang didampingi'),
                items: [
                  for (final m in members)
                    DropdownMenuItem(
                      value: m.userId,
                      child: Text(m.isMe ? '${m.name} (kamu)' : m.name),
                    ),
                ],
                onChanged: (v) => setState(() {
                  _patient = v;
                  if (_caregiver == v) _caregiver = null;
                }),
              )
            else
              InputDecorator(
                decoration: const InputDecoration(labelText: 'Yang didampingi'),
                child: Text('Kamu', style: theme.textTheme.bodyLarge),
              ),
            const SizedBox(height: 16),
            DropdownButtonFormField<int>(
              key: ValueKey(_patient),
              initialValue: _caregiver,
              decoration: const InputDecoration(labelText: 'Pendamping'),
              items: [
                for (final m in options)
                  DropdownMenuItem(
                    value: m.userId,
                    child: Text(m.isMe ? '${m.name} (kamu)' : m.name),
                  ),
              ],
              onChanged: (v) => setState(() => _caregiver = v),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: valid
                  ? () => Navigator.pop(context, (
                      caregiver: _caregiver!,
                      patient: _patient!,
                    ))
                  : null,
              child: const Text('Simpan pendamping'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChallengeSection extends StatelessWidget {
  const _ChallengeSection({required this.circleId, required this.challenges});

  final int circleId;
  final List<Challenge> challenges;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final format = DateFormat('d MMM', 'id');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          'Tantangan',
          trailing: TextButton.icon(
            onPressed: () => context.pushNamed(
              AppRoutes.challengeNewName,
              pathParameters: {'id': '$circleId'},
            ),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Buat'),
          ),
        ),
        if (challenges.isEmpty)
          AppCard(
            child: Text(
              'Belum ada tantangan di circle ini.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          )
        else
          CardList(
            children: [
              for (final c in challenges)
                ListRow(
                  leading: TintIcon(
                    icon: metricVisual(c.metric, p).$1,
                    color: metricVisual(c.metric, p).$2,
                  ),
                  title: c.title,
                  subtitle:
                      '${c.status.label} · ${format.format(c.startDate)}–'
                      '${format.format(c.endDate)}'
                      '${c.joined ? ' · Ikut' : ''}',
                  onTap: () => context.pushNamed(
                    AppRoutes.challengeName,
                    pathParameters: {'challengeId': '${c.id}'},
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

/// Privasi (PRD FR-4.5): metrik yang ditampilkan ke semua circle.
class _PrivacySection extends StatelessWidget {
  const _PrivacySection();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final circles = context.watch<CircleProvider>();
    final shared = circles.sharedMetrics;

    Future<void> toggle(SharedMetric metric, bool on) async {
      // CRUD Update: share_metrics di tabel user_settings.
      final ok = await circles.setMetricShared(metric, on);
      if (!ok && context.mounted) {
        showMessage(context, circles.errorMessage ?? 'Gagal menyimpan.');
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader('Privasi berbagi'),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Data hari ini yang terlihat oleh anggota semua circle-mu. '
                'Yang tidak dipilih tetap pribadi.',
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final m in SharedMetric.values)
                    FilterChip(
                      label: Text(m.label),
                      selected: shared.contains(m),
                      onSelected: (on) => toggle(m, on),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DangerZone extends StatelessWidget {
  const _DangerZone({required this.circle});

  final CircleDetail circle;

  Future<void> _confirm(BuildContext context) async {
    final owner = circle.isOwner;
    final ok = await confirmDestructive(
      context,
      title: owner ? 'Hapus ${circle.name}?' : 'Keluar dari ${circle.name}?',
      message: owner
          ? 'Circle, feed, tantangan, dan pendamping di dalamnya dihapus '
                'untuk semua anggota. Tindakan ini tidak bisa dibatalkan.'
          : 'Kamu tidak lagi melihat anggota & feed circle ini. Kamu bisa '
                'bergabung lagi dengan kode undangan.',
      confirmLabel: owner ? 'Hapus circle' : 'Keluar',
    );
    if (!ok || !context.mounted) return;
    final circles = context.read<CircleProvider>();
    final done = owner
        ? await circles.deleteCircle(circle.id)
        : await circles.leaveCircle(circle.id);
    if (!context.mounted) return;
    if (!done) {
      showMessage(context, circles.errorMessage ?? 'Gagal.');
      return;
    }
    showMessage(
      context,
      owner ? '${circle.name} dihapus.' : 'Kamu keluar dari ${circle.name}.',
    );
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        foregroundColor: scheme.error,
        side: BorderSide(color: scheme.error),
      ),
      onPressed: () => _confirm(context),
      icon: Icon(
        circle.isOwner ? Icons.delete_outline_rounded : Icons.logout_rounded,
      ),
      label: Text(circle.isOwner ? 'Hapus circle' : 'Keluar dari circle'),
    );
  }
}
