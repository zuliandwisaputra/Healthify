import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../app/theme.dart';
import '../../core/load_state.dart';
import '../../models/challenge.dart';
import '../../models/medication.dart';
import '../../providers/circle_provider.dart';
import '../../widgets/dose_status_chip.dart';
import '../../widgets/live_widgets.dart';
import '../../widgets/score_ring.dart';
import '../../widgets/state_views.dart';
import '../../widgets/surface.dart';
import '../../widgets/user_avatar.dart';

/// S12 Pendampingan: jadwal & status obat hari ini milik orang yang saya
/// dampingi. Hanya terbuka untuk pendamping (server membalas 404 jika bukan).
class CaregiverScreen extends StatefulWidget {
  const CaregiverScreen({super.key, required this.patientId});

  final int patientId;

  @override
  State<CaregiverScreen> createState() => _CaregiverScreenState();
}

class _CaregiverScreenState extends State<CaregiverScreen> {
  late final CircleProvider _circles;

  @override
  void initState() {
    super.initState();
    _circles = context.read<CircleProvider>();
    // WebSocket: dengarkan channel caregiver.{id} selama layar terbuka.
    _circles.watchPatient(widget.patientId);
    // CRUD Read: GET /api/caregiver/patients/{id}/today
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _circles.loadPatient(widget.patientId),
    );
  }

  @override
  void dispose() {
    // WebSocket: layar ditutup → channel ditinggalkan (unsubscribe).
    _circles.unwatchPatient(widget.patientId);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final circles = context.watch<CircleProvider>();
    final loaded = circles.patient(widget.patientId);
    final data = loaded.value;

    return Scaffold(
      appBar: AppBar(title: const Text('Pendampingan obat')),
      body: data == null
          ? (loaded.state == LoadState.error
                ? ErrorView(
                    message: loaded.error ?? 'Terjadi kesalahan.',
                    onRetry: () => circles.loadPatient(widget.patientId),
                  )
                : const LoadingView(message: 'Memuat status obat…'))
          : RefreshIndicator(
              onRefresh: () => circles.loadPatient(widget.patientId),
              child: ListView(
                padding: pagePadding(context, hasAppBar: true),
                children: [
                  _Summary(data: data),
                  SectionHeader(
                    'Jadwal hari ini',
                    trailing: LiveBadge(live: circles.isLive),
                  ),
                  if (data.doses.isEmpty)
                    AppCard(
                      child: Text(
                        '${data.name} tidak punya jadwal obat hari ini.',
                        style: Theme.of(context).textTheme.bodyLarge,
                      ),
                    )
                  else
                    CardList(
                      indent: 16,
                      children: [
                        for (final dose in data.doses)
                          LiveHighlight(
                            key: ValueKey(dose.id),
                            // Status berubah lewat WebSocket → baris disorot.
                            trigger: circles.doseChangedLive(dose.id)
                                ? dose.status
                                : null,
                            child: _DoseRow(dose: dose),
                          ),
                      ],
                    ),
                  const SizedBox(height: 12),
                  Text(
                    circles.isLive
                        ? 'Status berubah langsung saat ${data.name} menandai '
                              'obat atau saat dosis terlewat.'
                        : 'Tarik ke bawah untuk memperbarui status.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.data});

  final PatientToday data;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    final total = data.doses.length;
    final missed = data.doses
        .where((d) => d.status == DoseStatus.missed)
        .length;
    return AppCard(
      child: Row(
        children: [
          UserAvatar(name: data.name, imageUrl: data.avatarUrl, size: 52),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(data.name, style: theme.textTheme.titleLarge),
                Text(
                  total == 0
                      ? 'Tidak ada jadwal obat hari ini'
                      : '${data.taken} dari $total dosis diminum'
                            '${missed > 0 ? ' · $missed terlewat' : ''}',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: missed > 0 ? theme.colorScheme.error : p.label2,
                  ),
                ),
              ],
            ),
          ),
          if (total > 0)
            Semantics(
              label: 'Kepatuhan ${data.taken} dari $total',
              excludeSemantics: true,
              child: ProgressRing(
                value: data.taken / total,
                colors: [p.green],
                size: 60,
                strokeWidth: 7,
                child: Text(
                  '${data.taken}/$total',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _DoseRow extends StatelessWidget {
  const _DoseRow({required this.dose});

  final MedicationDose dose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 14, 12),
      child: Row(
        children: [
          SizedBox(
            width: 52,
            child: Text(
              DateFormat.Hm().format(dose.scheduledAt),
              style: theme.textTheme.titleSmall?.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(dose.medicationName, style: theme.textTheme.titleMedium),
                if (dose.dosage != null)
                  Text(dose.dosage!, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
          const SizedBox(width: 8),
          AnimatedSwitcher(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 250),
            switchInCurve: Curves.easeOutCubic,
            child: DoseStatusChip(
              key: ValueKey(dose.status),
              status: dose.status,
            ),
          ),
        ],
      ),
    );
  }
}
