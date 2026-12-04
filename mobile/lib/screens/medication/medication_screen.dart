import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/load_state.dart';
import '../../models/medication.dart';
import '../../providers/medication_provider.dart';
import '../../widgets/surface.dart';
import '../../widgets/score_ring.dart';
import '../../widgets/state_views.dart';

/// Hari ISO 1–7 → singkatan bahasa Indonesia.
const dayNames = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];

String describeDays(List<int> days) {
  if (days.length == 7) return 'Setiap hari';
  return ([...days]..sort()).map((d) => dayNames[d - 1]).join(', ');
}

/// S10 Obat: dosis hari ini (tandai diminum/dilewati) & daftar obat.
class MedicationScreen extends StatelessWidget {
  const MedicationScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final meds = context.watch<MedicationProvider>();
    void addNew() => context.goNamed(AppRoutes.medicationNewName);
    final active = meds.medications.where((m) => m.isActive).length;

    final header = LeafHeader(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          HeaderBar(
            eyebrow: active == 0
                ? 'Pengingat minum obat'
                : '$active obat aktif',
            title: 'Obat',
            actions: [
              HeaderButton(
                icon: Icons.add_rounded,
                tooltip: 'Tambah obat',
                onPressed: addNew,
              ),
            ],
          ),
          if (meds.todayDoses.isNotEmpty) ...[
            const SizedBox(height: 20),
            _AdherenceHeader(meds: meds),
          ],
        ],
      ),
    );
    final padding = bodyPadding(context);

    return AppPage(
      headerStatusBar: true,
      body: switch (meds.state) {
        LoadState.error when meds.medications.isEmpty => ListView(
          padding: EdgeInsets.zero,
          children: [
            header,
            ErrorView(
              message: meds.errorMessage ?? 'Terjadi kesalahan.',
              onRetry: meds.load,
            ),
          ],
        ),
        LoadState.idle ||
        LoadState.loading when meds.medications.isEmpty => ListView(
          padding: EdgeInsets.zero,
          children: [
            header,
            const SizedBox(
              height: 160,
              child: LoadingView(message: 'Memuat obat…'),
            ),
          ],
        ),
        _ when meds.medications.isEmpty => ListView(
          padding: EdgeInsets.zero,
          children: [
            header,
            const SizedBox(height: 24),
            EmptyView(
              icon: Icons.medication_rounded,
              title: 'Belum ada obat',
              message:
                  'Tambahkan obat rutin dan jam minumnya. Pendamping '
                  'diberi tahu jika terlewat.',
              action: FilledButton.icon(
                onPressed: addNew,
                icon: const Icon(Icons.add_rounded),
                label: const Text('Tambah obat pertama'),
              ),
            ),
          ],
        ),
        _ => RefreshIndicator(
          onRefresh: meds.load,
          child: ListView(
            padding: EdgeInsets.only(bottom: padding.bottom),
            children: [
              header,
              Padding(
                padding: padding.copyWith(bottom: 0, top: 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _TodayDoses(meds: meds),
                    const SectionHeader('Daftar obat'),
                    CardList(
                      children: [
                        for (final m in meds.medications)
                          _MedicationTile(medication: m),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      },
    );
  }
}

/// Ring kepatuhan hari ini di header hijau (lime di atas jalur transparan).
class _AdherenceHeader extends StatelessWidget {
  const _AdherenceHeader({required this.meds});

  final MedicationProvider meds;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    final adherence = meds.adherence;
    return Semantics(
      label:
          'Kepatuhan hari ini: ${adherence.taken} dari ${adherence.total} '
          'dosis diminum',
      excludeSemantics: true,
      child: Row(
        children: [
          ProgressRing(
            value: adherence.taken / adherence.total,
            colors: [p.lime],
            trackColor: Colors.white.withValues(alpha: 0.14),
            size: 76,
            strokeWidth: 9,
            child: Text(
              '${adherence.taken}/${adherence.total}',
              style: theme.textTheme.titleMedium?.copyWith(
                color: p.onHeader,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Kepatuhan hari ini',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: p.onHeader2,
                  ),
                ),
                Text(
                  '${adherence.taken} dari ${adherence.total} dosis diminum',
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: p.onHeader,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TodayDoses extends StatelessWidget {
  const _TodayDoses({required this.meds});

  final MedicationProvider meds;

  Future<void> _mark(
    BuildContext context,
    MedicationDose dose,
    DoseStatus status,
  ) async {
    final ok = await context.read<MedicationProvider>().markDose(dose, status);
    if (!context.mounted) return;
    if (!ok) {
      showMessage(context, meds.errorMessage ?? 'Gagal menyimpan.');
      return;
    }
    if (status == DoseStatus.pending) return;
    showMessage(
      context,
      '${dose.medicationName} ${status == DoseStatus.taken ? 'ditandai diminum' : 'dilewati'}.',
      action: SnackBarAction(
        label: 'Urungkan',
        onPressed: () => context.read<MedicationProvider>().markDose(
          dose.copyWith(status: status),
          DoseStatus.pending,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);

    if (meds.todayDoses.isEmpty) {
      return AppCard(
        child: Row(
          children: [
            TintIcon(icon: Icons.event_available_rounded, color: p.green),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Tidak ada jadwal obat hari ini.',
                style: theme.textTheme.bodyLarge,
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader('Jadwal hari ini'),
        CardList(
          indent: 16,
          children: [
            for (final dose in meds.todayDoses)
              _DoseRow(
                dose: dose,
                overdue: meds.isOverdue(dose),
                isNext: identical(dose, meds.nextDose),
                onMark: (status) => _mark(context, dose, status),
              ),
          ],
        ),
      ],
    );
  }
}

class _DoseRow extends StatelessWidget {
  const _DoseRow({
    required this.dose,
    required this.overdue,
    required this.isNext,
    required this.onMark,
  });

  final MedicationDose dose;
  final bool overdue;
  final bool isNext;
  final ValueChanged<DoseStatus> onMark;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final p = AppPalette.of(context);
    final time = DateFormat.Hm().format(dose.scheduledAt);
    final pending = dose.status == DoseStatus.pending;
    final compact = theme.textTheme.titleSmall;

    final Widget trailing = pending
        ? Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: p.label2,
                  textStyle: compact,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                ),
                onPressed: () => onMark(DoseStatus.skipped),
                child: const Text('Lewati'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: p.button,
                  foregroundColor: p.onButton,
                  minimumSize: const Size(48, 44),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  textStyle: compact,
                ),
                onPressed: () => onMark(DoseStatus.taken),
                child: const Text('Diminum'),
              ),
            ],
          )
        : _StatusChip(status: dose.status);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
      child: Row(
        children: [
          SizedBox(
            width: 52,
            child: Text(
              time,
              style: theme.textTheme.titleSmall?.copyWith(
                color: pending && (overdue || isNext) ? p.medText : p.label,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(dose.medicationName, style: theme.textTheme.titleMedium),
                Text(
                  [
                    if (dose.dosage != null) dose.dosage!,
                    if (overdue) 'sudah lewat',
                    if (dose.status == DoseStatus.taken && dose.takenAt != null)
                      'pukul ${DateFormat.Hm().format(dose.takenAt!)}',
                  ].join(' · '),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: overdue ? scheme.error : p.label2,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 4),
          trailing,
        ],
      ),
    );
  }
}

/// Status selalu berupa ikon + teks (tidak hanya warna).
class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});

  final DoseStatus status;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final p = AppPalette.of(context);
    final (icon, color) = switch (status) {
      DoseStatus.taken => (Icons.check_circle_rounded, p.greenText),
      DoseStatus.skipped => (Icons.remove_circle_outline_rounded, p.label2),
      DoseStatus.missed => (Icons.error_rounded, scheme.error),
      DoseStatus.pending => (Icons.schedule_rounded, p.label2),
    };
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: color, size: 20),
        const SizedBox(width: 4),
        Text(
          status.label,
          style: Theme.of(context).textTheme.titleSmall?.copyWith(color: color),
        ),
      ],
    );
  }
}

class _MedicationTile extends StatelessWidget {
  const _MedicationTile({required this.medication});

  final Medication medication;

  Future<void> _delete(BuildContext context) async {
    final ok = await confirmDestructive(
      context,
      title: 'Hapus ${medication.name}?',
      message:
          'Obat ini beserta riwayat dosisnya akan dihapus permanen dan '
          'pengingatnya berhenti.',
      confirmLabel: 'Hapus ${medication.name}',
    );
    if (!ok || !context.mounted) return;
    final meds = context.read<MedicationProvider>();
    final deleted = await meds.deleteMedication(medication.id);
    if (context.mounted) {
      showMessage(
        context,
        deleted
            ? '${medication.name} dihapus.'
            : meds.errorMessage ?? 'Gagal menghapus.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final m = medication;
    void edit() => context.goNamed(
      AppRoutes.medicationEditName,
      pathParameters: {'id': '${m.id}'},
    );
    return ListRow(
      leading: TintIcon(
        icon: Icons.medication_rounded,
        color: m.isActive ? p.med : p.label2,
      ),
      title: [m.name, if (m.dosage != null) m.dosage!].join(' · '),
      subtitle:
          '${m.times.join(', ')} · ${describeDays(m.daysOfWeek)}'
          '${m.isActive ? '' : ' · nonaktif'}',
      onTap: edit,
      chevron: false,
      trailing: PopupMenuButton<String>(
        tooltip: 'Pilihan ${m.name}',
        icon: Icon(Icons.more_horiz_rounded, color: p.label2),
        onSelected: (v) => v == 'edit' ? edit() : _delete(context),
        itemBuilder: (_) => const [
          PopupMenuItem(value: 'edit', child: Text('Ubah')),
          PopupMenuItem(value: 'delete', child: Text('Hapus')),
        ],
      ),
    );
  }
}
