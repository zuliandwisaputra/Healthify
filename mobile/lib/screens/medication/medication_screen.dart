import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../app/router.dart';
import '../../core/load_state.dart';
import '../../models/medication.dart';
import '../../providers/medication_provider.dart';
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

    return Scaffold(
      appBar: AppBar(title: const Text('Obat')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.goNamed(AppRoutes.medicationNewName),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Tambah obat'),
      ),
      body: switch (meds.state) {
        LoadState.error when meds.medications.isEmpty => ErrorView(
          message: meds.errorMessage ?? 'Terjadi kesalahan.',
          onRetry: meds.load,
        ),
        LoadState.idle || LoadState.loading when meds.medications.isEmpty =>
          const LoadingView(message: 'Memuat obat…'),
        _ when meds.medications.isEmpty => EmptyView(
          icon: Icons.medication_rounded,
          title: 'Belum ada obat',
          message:
              'Tambahkan obat rutin beserta jam minumnya. Healthify akan '
              'mengingatkanmu, dan pendamping diberi tahu jika terlewat.',
          action: FilledButton.icon(
            onPressed: () => context.goNamed(AppRoutes.medicationNewName),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Tambah obat pertama'),
          ),
        ),
        _ => RefreshIndicator(
          onRefresh: meds.load,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
            children: [
              _TodayDoses(meds: meds),
              const SizedBox(height: 24),
              Text(
                'Daftar obat',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              for (final m in meds.medications) ...[
                _MedicationTile(medication: m),
                const SizedBox(height: 8),
              ],
            ],
          ),
        ),
      },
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
    final adherence = meds.adherence;

    return SectionCard(
      title: 'Jadwal hari ini',
      icon: Icons.today_rounded,
      trailing: adherence.total == 0
          ? null
          : Text(
              '${adherence.taken}/${adherence.total} diminum',
              style: theme.textTheme.labelLarge,
            ),
      child: meds.todayDoses.isEmpty
          ? Text(
              'Tidak ada jadwal obat hari ini.',
              style: theme.textTheme.bodyMedium,
            )
          : Column(
              children: [
                for (final dose in meds.todayDoses)
                  _DoseRow(
                    dose: dose,
                    overdue: meds.isOverdue(dose),
                    onMark: (status) => _mark(context, dose, status),
                  ),
              ],
            ),
    );
  }
}

class _DoseRow extends StatelessWidget {
  const _DoseRow({
    required this.dose,
    required this.overdue,
    required this.onMark,
  });

  final MedicationDose dose;
  final bool overdue;
  final ValueChanged<DoseStatus> onMark;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final time = DateFormat.Hm().format(dose.scheduledAt);

    final Widget trailing = switch (dose.status) {
      DoseStatus.pending => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextButton(
            onPressed: () => onMark(DoseStatus.skipped),
            child: const Text('Lewati'),
          ),
          FilledButton(
            onPressed: () => onMark(DoseStatus.taken),
            child: const Text('Diminum'),
          ),
        ],
      ),
      _ => _StatusChip(status: dose.status),
    };

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          SizedBox(
            width: 56,
            child: Text(time, style: theme.textTheme.titleMedium),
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
                    color: overdue ? scheme.error : scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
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
    final (icon, color) = switch (status) {
      DoseStatus.taken => (Icons.check_circle_rounded, scheme.tertiary),
      DoseStatus.skipped => (
        Icons.remove_circle_outline_rounded,
        scheme.onSurfaceVariant,
      ),
      DoseStatus.missed => (Icons.error_rounded, scheme.error),
      DoseStatus.pending => (Icons.schedule_rounded, scheme.onSurfaceVariant),
    };
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: color, size: 20),
        const SizedBox(width: 4),
        Text(
          status.label,
          style: Theme.of(context).textTheme.labelLarge?.copyWith(color: color),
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
    final theme = Theme.of(context);
    final m = medication;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.goNamed(
          AppRoutes.medicationEditName,
          pathParameters: {'id': '${m.id}'},
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
          child: Row(
            children: [
              Icon(
                Icons.medication_rounded,
                color: m.isActive
                    ? theme.colorScheme.primary
                    : theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      [m.name, if (m.dosage != null) m.dosage!].join(' · '),
                      style: theme.textTheme.titleMedium,
                    ),
                    Text(
                      '${m.times.join(', ')} · ${describeDays(m.daysOfWeek)}'
                      '${m.isActive ? '' : ' · nonaktif'}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'Pilihan ${m.name}',
                onSelected: (v) => v == 'edit'
                    ? context.goNamed(
                        AppRoutes.medicationEditName,
                        pathParameters: {'id': '${m.id}'},
                      )
                    : _delete(context),
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'edit', child: Text('Ubah')),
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
