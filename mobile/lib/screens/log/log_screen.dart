import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/date_utils.dart';
import '../../core/load_state.dart';
import '../../models/daily_log.dart';
import '../../providers/health_provider.dart';
import '../../widgets/state_views.dart';

/// S5 Catat Harian: langkah, air, tidur, berat, mood & energi per tanggal.
class LogScreen extends StatelessWidget {
  const LogScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final health = context.watch<HealthProvider>();
    final log = health.selectedLog;

    return Scaffold(
      appBar: AppBar(title: const Text('Catat Harian')),
      body: Column(
        children: [
          _DateBar(date: health.selectedDate, isToday: health.isTodaySelected),
          Expanded(
            child: switch (health.selectedState) {
              LoadState.error when log == null => ErrorView(
                message: health.errorMessage ?? 'Terjadi kesalahan.',
                onRetry: () => health.selectDate(health.selectedDate),
              ),
              _ when log == null => const LoadingView(),
              _ => ListView(
                // Key per tanggal: isian form ikut berganti saat tanggal berubah.
                key: ValueKey(apiDate(log.date)),
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                children: [
                  _StepsCard(log: log),
                  const SizedBox(height: 12),
                  _WaterCard(log: log),
                  const SizedBox(height: 12),
                  _SleepCard(log: log),
                  const SizedBox(height: 12),
                  _WeightCard(log: log),
                  const SizedBox(height: 12),
                  _MoodCard(log: log),
                  if (log.isSaved) ...[
                    const SizedBox(height: 24),
                    _DeleteLogButton(log: log),
                  ],
                ],
              ),
            },
          ),
        ],
      ),
    );
  }
}

/// Tampilkan error dari provider jika aksi gagal.
void _reportFailure(BuildContext context, bool ok) {
  if (ok || !context.mounted) return;
  final health = context.read<HealthProvider>();
  showMessage(context, health.errorMessage ?? 'Gagal menyimpan. Coba lagi.');
}

class _DateBar extends StatelessWidget {
  const _DateBar({required this.date, required this.isToday});

  final DateTime date;
  final bool isToday;

  @override
  Widget build(BuildContext context) {
    final health = context.read<HealthProvider>();
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Hari sebelumnya',
            onPressed: () =>
                health.selectDate(date.subtract(const Duration(days: 1))),
            icon: const Icon(Icons.chevron_left_rounded),
          ),
          Expanded(
            child: TextButton.icon(
              onPressed: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: date,
                  firstDate: DateTime.now().subtract(const Duration(days: 365)),
                  lastDate: DateTime.now(),
                  helpText: 'Pilih tanggal catatan',
                );
                if (picked != null) await health.selectDate(picked);
              },
              icon: const Icon(Icons.calendar_month_rounded),
              label: Text(dayLabel(date), style: theme.textTheme.titleMedium),
            ),
          ),
          IconButton(
            tooltip: 'Hari berikutnya',
            onPressed: isToday
                ? null
                : () => health.selectDate(date.add(const Duration(days: 1))),
            icon: const Icon(Icons.chevron_right_rounded),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- Langkah

class _StepsCard extends StatelessWidget {
  const _StepsCard({required this.log});

  final DailyLog log;

  Future<void> _editManually(BuildContext context) async {
    final value = await _askNumber(
      context,
      title: 'Ubah jumlah langkah',
      label: 'Langkah',
      initial: '${log.steps}',
      suffix: 'langkah',
      validator: (v) {
        final n = int.tryParse(v);
        if (n == null) return 'Isi angka.';
        if (n < 0 || n > 100000) return 'Isi antara 0–100.000.';
        return null;
      },
    );
    if (value == null || !context.mounted) return;
    final ok = await context.read<HealthProvider>().setSteps(int.parse(value));
    if (context.mounted) _reportFailure(context, ok);
  }

  @override
  Widget build(BuildContext context) {
    final health = context.watch<HealthProvider>();
    final theme = Theme.of(context);
    final goal = health.goals.steps;

    final String sensorText = switch (health.sensorStatus) {
      _ when !health.isTodaySelected => 'Sensor hanya menghitung hari ini.',
      SensorStatus.active =>
        health.pendingSteps > 0
            ? 'Sensor aktif · ${thousands(health.pendingSteps)} langkah '
                  'menunggu sinkron'
            : 'Sensor aktif selama aplikasi terbuka',
      SensorStatus.unavailable =>
        'Sensor langkah tidak tersedia di perangkat ini. Isi secara manual.',
      SensorStatus.unknown => 'Menunggu sensor langkah…',
    };

    return SectionCard(
      title: 'Langkah',
      icon: Icons.directions_walk_rounded,
      trailing: TextButton(
        onPressed: health.isBusy ? null : () => _editManually(context),
        child: const Text('Isi manual'),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${thousands(log.steps)} / ${thousands(goal)}',
            style: theme.textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          _Progress(value: log.steps / goal),
          const SizedBox(height: 8),
          Text(
            sensorText,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- Air

class _WaterCard extends StatelessWidget {
  const _WaterCard({required this.log});

  final DailyLog log;

  Future<void> _add(BuildContext context, int ml) async {
    final ok = await context.read<HealthProvider>().addWater(ml);
    if (context.mounted) _reportFailure(context, ok);
  }

  /// Hapus input air langsung + tombol Urungkan (aksi rutin & bisa dibatalkan).
  Future<void> _delete(BuildContext context, WaterEntry entry) async {
    final health = context.read<HealthProvider>();
    final ok = await health.deleteWater(entry);
    if (!context.mounted) return;
    if (!ok) return _reportFailure(context, ok);
    showMessage(
      context,
      '${entry.amountMl} ml dihapus.',
      action: SnackBarAction(
        label: 'Urungkan',
        onPressed: () => health.addWater(entry.amountMl),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final health = context.watch<HealthProvider>();
    final theme = Theme.of(context);
    final goal = health.goals.waterMl;

    return SectionCard(
      title: 'Minum air',
      icon: Icons.water_drop_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${thousands(log.waterMl)} / ${thousands(goal)} ml',
            style: theme.textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          _Progress(value: log.waterMl / goal),
          const SizedBox(height: 12),
          Row(
            children: [
              for (final ml in const [150, 250, 500]) ...[
                Expanded(
                  child: FilledButton.tonal(
                    onPressed: health.isBusy ? null : () => _add(context, ml),
                    child: Text('+$ml ml'),
                  ),
                ),
                if (ml != 500) const SizedBox(width: 8),
              ],
            ],
          ),
          if (log.waterEntries.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              'Riwayat minum',
              style: theme.textTheme.labelLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            for (final entry in log.waterEntries.reversed)
              ListTile(
                contentPadding: EdgeInsets.zero,
                minTileHeight: 48,
                leading: const Icon(Icons.local_drink_outlined),
                title: Text('${entry.amountMl} ml'),
                subtitle: Text(DateFormat.Hm().format(entry.loggedAt)),
                trailing: IconButton(
                  tooltip:
                      'Hapus ${entry.amountMl} ml pukul '
                      '${DateFormat.Hm().format(entry.loggedAt)}',
                  onPressed: health.isBusy
                      ? null
                      : () => _delete(context, entry),
                  icon: const Icon(Icons.delete_outline_rounded),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- Tidur

class _SleepCard extends StatefulWidget {
  const _SleepCard({required this.log});

  final DailyLog log;

  @override
  State<_SleepCard> createState() => _SleepCardState();
}

class _SleepCardState extends State<_SleepCard> {
  late TimeOfDay? _bed = parseHhmm(widget.log.bedTime);
  late TimeOfDay? _wake = parseHhmm(widget.log.wakeTime);

  bool get _changed =>
      _bed != null &&
      _wake != null &&
      (hhmm(_bed!) != widget.log.bedTime ||
          hhmm(_wake!) != widget.log.wakeTime);

  Future<void> _pick({required bool bed}) async {
    final picked = await showTimePicker(
      context: context,
      initialTime:
          (bed ? _bed : _wake) ??
          (bed
              ? const TimeOfDay(hour: 22, minute: 0)
              : const TimeOfDay(hour: 5, minute: 0)),
      helpText: bed ? 'Jam tidur' : 'Jam bangun',
    );
    if (picked == null) return;
    setState(() => bed ? _bed = picked : _wake = picked);
  }

  Future<void> _save() async {
    final ok = await context.read<HealthProvider>().saveSleep(_bed!, _wake!);
    if (mounted) _reportFailure(context, ok);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final busy = context.watch<HealthProvider>().isBusy;
    final minutes = _bed != null && _wake != null
        ? minutesBetween(_bed!, _wake!)
        : widget.log.sleepMinutes;

    return SectionCard(
      title: 'Tidur',
      icon: Icons.bedtime_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            minutes == null ? 'Belum dicatat' : sleepDuration(minutes),
            style: theme.textTheme.headlineSmall,
          ),
          Text(
            'Tidur ideal 7–9 jam. Dicatat pada tanggal bangun.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _pick(bed: true),
                  icon: const Icon(Icons.nightlight_round),
                  label: Text(_bed == null ? 'Jam tidur' : hhmm(_bed!)),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _pick(bed: false),
                  icon: const Icon(Icons.wb_sunny_rounded),
                  label: Text(_wake == null ? 'Jam bangun' : hhmm(_wake!)),
                ),
              ),
            ],
          ),
          if (_changed) ...[
            const SizedBox(height: 8),
            FilledButton(
              onPressed: busy ? null : _save,
              child: const Text('Simpan tidur'),
            ),
          ],
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- Berat

class _WeightCard extends StatelessWidget {
  const _WeightCard({required this.log});

  final DailyLog log;

  Future<void> _edit(BuildContext context) async {
    final value = await _askNumber(
      context,
      title: 'Berat badan',
      label: 'Berat (kg)',
      initial: log.weightKg == null ? '' : _formatKg(log.weightKg!),
      suffix: 'kg',
      decimal: true,
      validator: (v) {
        final kg = double.tryParse(v.replaceAll(',', '.'));
        if (kg == null) return 'Isi angka, mis. 60,5.';
        if (kg < 20 || kg > 300) return 'Isi antara 20–300 kg.';
        return null;
      },
    );
    if (value == null || !context.mounted) return;
    final ok = await context.read<HealthProvider>().saveWeight(
      double.parse(value.replaceAll(',', '.')),
    );
    if (context.mounted) _reportFailure(context, ok);
  }

  static String _formatKg(double kg) => NumberFormat('0.#', 'id').format(kg);

  @override
  Widget build(BuildContext context) {
    final busy = context.watch<HealthProvider>().isBusy;
    return SectionCard(
      title: 'Berat badan',
      icon: Icons.monitor_weight_rounded,
      trailing: TextButton(
        onPressed: busy ? null : () => _edit(context),
        child: Text(log.weightKg == null ? 'Isi' : 'Ubah'),
      ),
      child: Text(
        log.weightKg == null
            ? 'Belum dicatat'
            : '${_formatKg(log.weightKg!)} kg',
        style: Theme.of(context).textTheme.headlineSmall,
      ),
    );
  }
}

// ---------------------------------------------------------------- Mood

class _MoodCard extends StatefulWidget {
  const _MoodCard({required this.log});

  final DailyLog log;

  @override
  State<_MoodCard> createState() => _MoodCardState();
}

class _MoodCardState extends State<_MoodCard> {
  static const _moods = [
    (Icons.sentiment_very_dissatisfied_rounded, 'Buruk'),
    (Icons.sentiment_dissatisfied_rounded, 'Kurang'),
    (Icons.sentiment_neutral_rounded, 'Biasa'),
    (Icons.sentiment_satisfied_rounded, 'Baik'),
    (Icons.sentiment_very_satisfied_rounded, 'Sangat baik'),
  ];

  late int? _mood = widget.log.mood;
  late int? _energy = widget.log.energy;
  late final _note = TextEditingController(text: widget.log.note ?? '');

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  bool get _changed =>
      _mood != widget.log.mood ||
      _energy != widget.log.energy ||
      _note.text.trim() != (widget.log.note ?? '');

  Future<void> _save() async {
    final ok = await context.read<HealthProvider>().saveMood(
      mood: _mood!,
      energy: _energy,
      note: _note.text,
    );
    if (!mounted) return;
    _reportFailure(context, ok);
    if (ok) FocusScope.of(context).unfocus();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final busy = context.watch<HealthProvider>().isBusy;

    return SectionCard(
      title: 'Mood & energi',
      icon: Icons.mood_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Bagaimana perasaanmu?', style: theme.textTheme.labelLarge),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var i = 0; i < _moods.length; i++)
                _MoodOption(
                  icon: _moods[i].$1,
                  label: _moods[i].$2,
                  selected: _mood == i + 1,
                  onTap: () => setState(() => _mood = i + 1),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            'Energi (1 = lemas, 5 = bersemangat)',
            style: theme.textTheme.labelLarge,
          ),
          const SizedBox(height: 8),
          SegmentedButton<int>(
            segments: [
              for (var i = 1; i <= 5; i++)
                ButtonSegment(value: i, label: Text('$i')),
            ],
            selected: {?_energy},
            emptySelectionAllowed: true,
            showSelectedIcon: false,
            style: const ButtonStyle(
              minimumSize: WidgetStatePropertyAll(Size(0, 48)),
            ),
            onSelectionChanged: (s) =>
                setState(() => _energy = s.isEmpty ? null : s.first),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _note,
            maxLength: 500,
            maxLines: 2,
            minLines: 1,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              labelText: 'Catatan singkat (opsional)',
              hintText: 'Mis. kurang tidur karena lembur',
            ),
          ),
          if (_changed) ...[
            const SizedBox(height: 8),
            FilledButton(
              onPressed: busy || _mood == null ? null : _save,
              child: Text(_mood == null ? 'Pilih mood dulu' : 'Simpan mood'),
            ),
          ],
        ],
      ),
    );
  }
}

class _MoodOption extends StatelessWidget {
  const _MoodOption({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      label: 'Mood $label',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 200),
          width: 60,
          padding: const EdgeInsets.symmetric(vertical: 6),
          decoration: BoxDecoration(
            color: selected ? scheme.secondaryContainer : null,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? scheme.primary : scheme.outlineVariant,
              width: selected ? 2 : 1,
            ),
          ),
          child: Column(
            children: [
              Icon(
                icon,
                size: 30,
                color: selected ? scheme.primary : scheme.onSurfaceVariant,
              ),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- Hapus

class _DeleteLogButton extends StatelessWidget {
  const _DeleteLogButton({required this.log});

  final DailyLog log;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        foregroundColor: scheme.error,
        side: BorderSide(color: scheme.error),
      ),
      onPressed: () async {
        final label = dayLabel(log.date);
        final ok = await confirmDestructive(
          context,
          title: 'Hapus catatan $label?',
          message:
              'Langkah, air, tidur, berat, dan mood pada tanggal ini akan '
              'dihapus permanen.',
          confirmLabel: 'Hapus catatan',
        );
        if (!ok || !context.mounted) return;
        final deleted = await context.read<HealthProvider>().deleteLog(
          log.date,
        );
        if (!context.mounted) return;
        if (deleted) {
          showMessage(context, 'Catatan $label dihapus.');
        } else {
          _reportFailure(context, deleted);
        }
      },
      icon: const Icon(Icons.delete_outline_rounded),
      label: const Text('Hapus catatan tanggal ini'),
    );
  }
}

// ---------------------------------------------------------------- bantu

class _Progress extends StatelessWidget {
  const _Progress({required this.value});

  final double value;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(8),
    child: LinearProgressIndicator(
      value: value.clamp(0, 1).toDouble(),
      minHeight: 10,
    ),
  );
}

/// Dialog isian angka dengan validasi (langkah / berat badan).
Future<String?> _askNumber(
  BuildContext context, {
  required String title,
  required String label,
  required String initial,
  required String suffix,
  required String? Function(String value) validator,
  bool decimal = false,
}) => showDialog<String>(
  context: context,
  builder: (_) => _NumberDialog(
    title: title,
    label: label,
    initial: initial,
    suffix: suffix,
    validator: validator,
    decimal: decimal,
  ),
);

/// Dialog memiliki controller sendiri sehingga dibuang setelah dialog
/// benar-benar tertutup (bukan saat animasi tutup masih berjalan).
class _NumberDialog extends StatefulWidget {
  const _NumberDialog({
    required this.title,
    required this.label,
    required this.initial,
    required this.suffix,
    required this.validator,
    required this.decimal,
  });

  final String title;
  final String label;
  final String initial;
  final String suffix;
  final String? Function(String value) validator;
  final bool decimal;

  @override
  State<_NumberDialog> createState() => _NumberDialogState();
}

class _NumberDialogState extends State<_NumberDialog> {
  late final _controller = TextEditingController(text: widget.initial);
  final _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    if (_formKey.currentState!.validate()) {
      Navigator.pop(context, _controller.text.trim());
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: Form(
      key: _formKey,
      child: TextFormField(
        controller: _controller,
        autofocus: true,
        keyboardType: TextInputType.numberWithOptions(decimal: widget.decimal),
        inputFormatters: [
          FilteringTextInputFormatter.allow(
            RegExp(widget.decimal ? r'[0-9.,]' : r'[0-9]'),
          ),
        ],
        decoration: InputDecoration(
          labelText: widget.label,
          suffixText: widget.suffix,
        ),
        validator: (v) => widget.validator(v?.trim() ?? ''),
        onFieldSubmitted: (_) => _submit(),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Batal'),
      ),
      FilledButton(onPressed: _submit, child: const Text('Simpan')),
    ],
  );
}
