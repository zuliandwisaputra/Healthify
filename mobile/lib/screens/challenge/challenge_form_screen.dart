import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/date_utils.dart';
import '../../models/challenge.dart';
import '../../providers/circle_provider.dart';
import '../../widgets/circle_visuals.dart';
import '../../widgets/goal_stepper.dart';
import '../../widgets/state_views.dart';
import '../../widgets/surface.dart';

/// Form buat tantangan di circle [circleId], atau ubah tantangan
/// [challengeId] yang belum dimulai (PRD FR-5.1: durasi 3–30 hari).
class ChallengeFormScreen extends StatefulWidget {
  const ChallengeFormScreen({super.key, this.circleId, this.challengeId});

  final int? circleId;
  final int? challengeId;

  @override
  State<ChallengeFormScreen> createState() => _ChallengeFormScreenState();
}

class _ChallengeFormScreenState extends State<ChallengeFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  ChallengeMetric _metric = ChallengeMetric.steps;
  int _target = ChallengeMetric.steps.defaultTarget;
  int _days = 7;
  DateTime _start = dateOnly(DateTime.now());

  /// Judul otomatis mengikuti pilihan sampai pengguna mengetiknya sendiri.
  bool _titleEdited = false;
  int? _circleId;

  bool get _isEdit => widget.challengeId != null;

  @override
  void initState() {
    super.initState();
    _circleId = widget.circleId;
    final existing = _isEdit
        ? context.read<CircleProvider>().challengeById(widget.challengeId!)
        : null;
    if (existing != null) {
      _circleId = existing.circleId;
      _metric = existing.metric;
      _target = existing.dailyTarget;
      _days = existing.durationDays;
      _start = existing.startDate;
      _title.text = existing.title;
      _titleEdited = true;
    } else {
      _title.text = _suggestedTitle();
    }
  }

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  String _suggestedTitle() => switch (_metric) {
    ChallengeMetric.steps => '$_days hari ${thousands(_target)} langkah',
    ChallengeMetric.water => '$_days hari minum ${thousands(_target)} ml',
  };

  void _update(VoidCallback change) {
    setState(() {
      change();
      if (!_titleEdited) _title.text = _suggestedTitle();
    });
  }

  DateTime get _end => _start.add(Duration(days: _days - 1));

  Future<void> _pickStart() async {
    final today = dateOnly(DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: _start.isBefore(today) ? today : _start,
      firstDate: today,
      lastDate: today.add(const Duration(days: 30)),
      helpText: 'Tanggal mulai',
    );
    if (picked != null) setState(() => _start = dateOnly(picked));
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate() || _circleId == null) return;
    final input = ChallengeInput(
      circleId: _circleId!,
      title: _title.text,
      metric: _metric,
      dailyTarget: _target,
      startDate: _start,
      durationDays: _days,
    );
    final circles = context.read<CircleProvider>();
    if (_isEdit) {
      // CRUD Update: PUT /api/challenges/{id}
      final ok = await circles.updateChallenge(widget.challengeId!, input);
      if (!mounted) return;
      if (!ok) {
        showMessage(context, circles.errorMessage ?? 'Gagal menyimpan.');
        return;
      }
      showMessage(context, 'Tantangan diperbarui.');
      context.pop();
      return;
    }
    // CRUD Create: POST /api/challenges (pembuat otomatis ikut).
    final created = await circles.createChallenge(input);
    if (!mounted) return;
    if (created == null) {
      showMessage(context, circles.errorMessage ?? 'Gagal menyimpan.');
      return;
    }
    showMessage(context, 'Tantangan dibuat. Ajak anggota circle ikut!');
    context.pushReplacementNamed(
      AppRoutes.challengeName,
      pathParameters: {'challengeId': '${created.id}'},
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    final busy = context.select<CircleProvider, bool>((c) => c.isBusy);
    final format = DateFormat('EEEE, d MMM yyyy', 'id');
    final (icon, color) = metricVisual(_metric, p);

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEdit ? 'Ubah tantangan' : 'Buat tantangan'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: pagePadding(context, hasAppBar: true),
          children: [
            Text('Jenis tantangan', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            SegmentedButton<ChallengeMetric>(
              segments: [
                for (final m in ChallengeMetric.values)
                  ButtonSegment(
                    value: m,
                    icon: Icon(metricVisual(m, p).$1),
                    label: Text(m.label),
                  ),
              ],
              selected: {_metric},
              onSelectionChanged: (s) => _update(() {
                _metric = s.first;
                _target = _metric.defaultTarget;
              }),
            ),
            const SizedBox(height: 16),
            GoalStepper(
              color: color,
              icon: icon,
              label: 'Target harian',
              value: _target,
              display: metricAmount(_metric, _target),
              step: _metric.step,
              min: _metric.minTarget,
              max: _metric.maxTarget,
              onChanged: (v) => _update(() => _target = v),
            ),
            GoalStepper(
              color: p.green,
              icon: Icons.date_range_rounded,
              label: 'Durasi',
              value: _days,
              display: '$_days hari',
              step: 1,
              min: 3,
              max: 30,
              onChanged: (v) => _update(() => _days = v),
            ),
            const SizedBox(height: 8),
            CardList(
              children: [
                ListRow(
                  leading: TintIcon(
                    icon: Icons.event_rounded,
                    color: p.green,
                    size: 40,
                  ),
                  title: 'Mulai',
                  subtitle: format.format(_start),
                  trailing: Text(
                    'Ubah',
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: p.greenText,
                    ),
                  ),
                  chevron: false,
                  onTap: _pickStart,
                ),
                ListRow(
                  leading: TintIcon(
                    icon: Icons.flag_rounded,
                    color: p.green,
                    size: 40,
                  ),
                  title: 'Selesai',
                  subtitle: format.format(_end),
                ),
              ],
            ),
            const SizedBox(height: 20),
            TextFormField(
              controller: _title,
              maxLength: 60,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Judul tantangan'),
              onChanged: (_) => _titleEdited = true,
              validator: (value) => (value?.trim().length ?? 0) < 3
                  ? 'Judul minimal 3 karakter.'
                  : null,
            ),
            const SizedBox(height: 8),
            Text(
              'Total target: ${metricAmount(_metric, _target * _days)} selama '
              '$_days hari. Peringkat diurutkan dari total terbanyak.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: busy ? null : _save,
              child: busy
                  ? const SizedBox.square(
                      dimension: 24,
                      child: CircularProgressIndicator(strokeWidth: 2.5),
                    )
                  : Text(_isEdit ? 'Simpan perubahan' : 'Buat tantangan'),
            ),
          ],
        ),
      ),
    );
  }
}
