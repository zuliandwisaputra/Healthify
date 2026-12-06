import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../app/theme.dart';
import '../../core/date_utils.dart';
import '../../core/load_state.dart';
import '../../models/daily_log.dart';
import '../../models/fasting_mode.dart';
import '../../providers/health_provider.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/surface.dart';
import '../../widgets/state_views.dart';
import '../home/home_screen.dart' show moodLevels;

/// S5 Catat Harian: langkah, air, tidur, berat, mood & energi per tanggal.
class LogScreen extends StatelessWidget {
  const LogScreen({super.key});

  Future<void> _pickDate(BuildContext context) async {
    final health = context.read<HealthProvider>();
    final picked = await showDatePicker(
      context: context,
      initialDate: health.selectedDate,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now(),
      helpText: 'Pilih tanggal catatan',
    );
    if (picked != null) await health.selectDate(picked);
  }

  @override
  Widget build(BuildContext context) {
    final health = context.watch<HealthProvider>();
    final log = health.selectedLog;
    final isToday = isSameDay(health.selectedDate, DateTime.now());
    final header = [
      LeafHeader(
        leafOnLeft: true,
        child: Column(
          children: [
            HeaderBar(
              eyebrow: DateFormat(
                'EEEE, d MMMM',
                'id',
              ).format(health.selectedDate),
              title: isToday ? 'Catat hari ini' : 'Catat harian',
              actions: [
                HeaderButton(
                  icon: Icons.calendar_month_rounded,
                  tooltip: 'Pilih tanggal',
                  onPressed: () => _pickDate(context),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _WeekStrip(selected: health.selectedDate),
          ],
        ),
      ),
    ];

    final padding = bodyPadding(context);
    return AppPage(
      headerStatusBar: true,
      body: switch (health.selectedState) {
        LoadState.error when log == null => ListView(
          padding: EdgeInsets.zero,
          children: [
            ...header,
            ErrorView(
              message: health.errorMessage ?? 'Terjadi kesalahan.',
              onRetry: () => health.selectDate(health.selectedDate),
            ),
          ],
        ),
        _ when log == null => ListView(
          padding: EdgeInsets.zero,
          children: [
            ...header,
            const SizedBox(height: 160, child: LoadingView()),
          ],
        ),
        _ => ListView(
          // Key per tanggal: isian form ikut berganti saat tanggal berubah.
          key: ValueKey(apiDate(log.date)),
          padding: EdgeInsets.only(bottom: padding.bottom),
          children: [
            ...header,
            Padding(
              padding: padding.copyWith(bottom: 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _WaterCard(log: log),
                  const SizedBox(height: 12),
                  _StepsCard(log: log),
                  const SizedBox(height: 12),
                  _SleepCard(log: log),
                  const SizedBox(height: 12),
                  _MoodCard(log: log),
                  const SizedBox(height: 12),
                  _WeightCard(log: log),
                  if (log.isSaved) ...[
                    const SizedBox(height: 16),
                    _DeleteLogButton(log: log),
                  ],
                ],
              ),
            ),
          ],
        ),
      },
    );
  }
}

/// Tampilkan error dari provider jika aksi gagal.
void _reportFailure(BuildContext context, bool ok) {
  if (ok || !context.mounted) return;
  final health = context.read<HealthProvider>();
  showMessage(context, health.errorMessage ?? 'Gagal menyimpan. Coba lagi.');
}

/// Pita 7 hari di header hijau: ketuk tanggal untuk pindah catatan.
/// Tanggal terpilih berlatar lime.
class _WeekStrip extends StatelessWidget {
  const _WeekStrip({required this.selected});

  final DateTime selected;

  static const _names = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];

  @override
  Widget build(BuildContext context) {
    final health = context.read<HealthProvider>();
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    final today = dateOnly(DateTime.now());
    // Jendela 7 hari: tanggal terpilih di tengah, tidak melewati hari ini.
    var end = dateOnly(selected).add(const Duration(days: 3));
    if (end.isAfter(today)) end = today;
    final days = [for (var i = 6; i >= 0; i--) end.subtract(Duration(days: i))];

    return Row(
      children: [
        for (final day in days) ...[
          if (day != days.first) const SizedBox(width: 6),
          Expanded(
            child: Builder(
              builder: (context) {
                final isSelected = isSameDay(day, selected);
                final shape = RoundedSuperellipseBorder(
                  borderRadius: BorderRadius.circular(16),
                );
                return Semantics(
                  button: true,
                  selected: isSelected,
                  label: DateFormat('EEEE, d MMMM', 'id').format(day),
                  excludeSemantics: true,
                  child: Material(
                    color: isSelected
                        ? p.lime
                        : Colors.white.withValues(alpha: 0.1),
                    shape: shape,
                    child: InkWell(
                      onTap: () => health.selectDate(day),
                      customBorder: shape,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 64),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              _names[day.weekday - 1],
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: isSelected
                                    ? p.onLime
                                    : const Color(0xFFE7F0EA),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${day.day}',
                              style: theme.textTheme.titleLarge?.copyWith(
                                color: isSelected ? p.onLime : p.onHeader,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ],
    );
  }
}

/// Angka besar + satuan/target kecil, mis. "1.250 / 2.000 ml".
class _BigValue extends StatelessWidget {
  const _BigValue(this.value, [this.suffix, this.color]);

  final String value;
  final String? suffix;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text.rich(
      TextSpan(
        text: value,
        style: theme.textTheme.displaySmall?.copyWith(
          color: color,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
        children: [
          if (suffix != null)
            TextSpan(
              text: suffix,
              style: theme.textTheme.titleSmall?.copyWith(
                color: color ?? AppPalette.of(context).label2,
                letterSpacing: 0,
              ),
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
    final p = AppPalette.of(context);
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
      color: p.steps,
      trailing: TextButton(
        onPressed: health.isBusy ? null : () => _editManually(context),
        child: const Text('Isi manual'),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _BigValue(thousands(log.steps), ' / ${thousands(goal)}'),
          const SizedBox(height: 10),
          SoftBar(value: log.steps / goal, color: p.steps),
          const SizedBox(height: 10),
          Row(
            children: [
              health.sensorStatus == SensorStatus.active &&
                      health.isTodaySelected
                  ? Container(
                      width: 8,
                      height: 8,
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      decoration: BoxDecoration(
                        color: p.green,
                        shape: BoxShape.circle,
                      ),
                    )
                  : Icon(Icons.info_outline_rounded, size: 16, color: p.label2),
              const SizedBox(width: 6),
              Expanded(
                child: Text(sensorText, style: theme.textTheme.bodySmall),
              ),
            ],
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
    final p = AppPalette.of(context);
    final goal = health.goals.waterMl;
    final left = goal - log.waterMl;
    final fasting = context.select<SettingsProvider, FastingMode>(
      (s) => s.fastingMode,
    );

    // Kartu biru muda seperti mockup: fokus utama layar Catat.
    final cardColor = p.isDark ? p.tint(p.water) : const Color(0xFFE8F4FD);
    final strong = p.isDark ? p.waterText : const Color(0xFF0C4A6E);

    return SectionCard(
      title: 'Minum air',
      icon: Icons.water_drop_rounded,
      color: p.water,
      cardColor: cardColor,
      borderColor: p.isDark ? p.separator : const Color(0xFFD3E9F8),
      iconBackground: p.card,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _BigValue(thousands(log.waterMl), ' / ${thousands(goal)} ml', strong),
          const SizedBox(height: 12),
          SoftBar(
            value: log.waterMl / goal,
            color: p.water,
            height: 10,
            trackColor: p.card,
          ),
          const SizedBox(height: 8),
          Text(
            left > 0
                ? 'Kurang ${thousands(left)} ml lagi'
                : 'Target hari ini tercapai',
            style: theme.textTheme.bodySmall?.copyWith(color: strong),
          ),
          if (fasting.enabled) ...[
            const SizedBox(height: 8),
            // Mode Puasa: target dibagi ke rentang berbuka–sahur (FR-7.2).
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.nightlight_round, size: 16, color: strong),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Mode Puasa: minum ${clockLabel(fasting.iftar)}–'
                    '${clockLabel(fasting.sahur)}, '
                    '±${thousands(fasting.waterPerReminder(goal))} ml '
                    'tiap 2 jam',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: strong,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              for (final ml in const [150, 250, 500]) ...[
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      // Tombol tengah (250 ml, paling sering) ditonjolkan.
                      backgroundColor: ml == 250 ? p.waterText : p.card,
                      foregroundColor: ml == 250
                          ? (p.isDark ? const Color(0xFF082F49) : Colors.white)
                          : p.waterText,
                      minimumSize: const Size(0, 50),
                      padding: EdgeInsets.zero,
                      textStyle: theme.textTheme.titleSmall,
                    ),
                    onPressed: health.isBusy ? null : () => _add(context, ml),
                    child: Text('+$ml ml'),
                  ),
                ),
                if (ml != 500) const SizedBox(width: 8),
              ],
            ],
          ),
          if (log.waterEntries.isNotEmpty) ...[
            const SizedBox(height: 8),
            for (final entry in log.waterEntries.reversed)
              Row(
                children: [
                  Icon(Icons.local_drink_rounded, size: 18, color: p.water),
                  const SizedBox(width: 10),
                  Text(
                    DateFormat.Hm().format(entry.loggedAt),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: strong,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      '${entry.amountMl} ml',
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: strong,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip:
                        'Hapus ${entry.amountMl} ml pukul '
                        '${DateFormat.Hm().format(entry.loggedAt)}',
                    onPressed: health.isBusy
                        ? null
                        : () => _delete(context, entry),
                    icon: Icon(Icons.close_rounded, size: 20, color: strong),
                  ),
                ],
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

    final p = AppPalette.of(context);
    return SectionCard(
      title: 'Tidur',
      icon: Icons.bedtime_rounded,
      color: p.sleep,
      trailing: Text('Ideal 7–9 jam', style: theme.textTheme.bodySmall),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          minutes == null
              ? Text('Belum dicatat', style: theme.textTheme.headlineSmall)
              : _BigValue(sleepDuration(minutes)),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _TimeTile(
                  icon: Icons.nightlight_round,
                  label: 'Jam tidur',
                  value: _bed == null ? null : hhmm(_bed!),
                  onTap: () => _pick(bed: true),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _TimeTile(
                  icon: Icons.wb_sunny_rounded,
                  label: 'Jam bangun',
                  value: _wake == null ? null : hhmm(_wake!),
                  onTap: () => _pick(bed: false),
                ),
              ),
            ],
          ),
          if (_changed) ...[
            const SizedBox(height: 10),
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

/// Kotak jam yang bisa diketuk (isian netral ala iOS).
class _TimeTile extends StatelessWidget {
  const _TimeTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String? value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    return Semantics(
      button: true,
      label: '$label: ${value ?? 'belum diatur'}',
      excludeSemantics: true,
      child: Material(
        color: p.fill,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            child: Row(
              children: [
                Icon(icon, size: 20, color: p.sleep),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label, style: theme.textTheme.bodySmall),
                      Text(value ?? 'Atur', style: theme.textTheme.titleMedium),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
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
    return CardList(
      children: [
        ListRow(
          leading: TintIcon(
            icon: Icons.monitor_weight_rounded,
            color: AppPalette.of(context).green,
          ),
          title: 'Berat badan',
          value: log.weightKg == null
              ? 'Isi'
              : '${_formatKg(log.weightKg!)} kg',
          onTap: busy ? null : () => _edit(context),
        ),
      ],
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

    final p = AppPalette.of(context);
    return SectionCard(
      title: 'Mood & energi',
      icon: Icons.mood_rounded,
      color: p.mood,
      trailing: _mood == null
          ? null
          : Text(moodLevels[_mood! - 1].$2, style: theme.textTheme.titleSmall),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Bagaimana perasaanmu?', style: theme.textTheme.bodySmall),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var i = 0; i < moodLevels.length; i++)
                _MoodOption(
                  icon: moodLevels[i].$1,
                  label: moodLevels[i].$2,
                  selected: _mood == i + 1,
                  onTap: () => setState(() => _mood = i + 1),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            'Energi (1 = lemas, 5 = bersemangat)',
            style: theme.textTheme.bodySmall,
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
    final p = AppPalette.of(context);
    return Tooltip(
      message: 'Mood $label',
      child: Semantics(
        button: true,
        selected: selected,
        label: 'Mood $label',
        excludeSemantics: true,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: AnimatedContainer(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 200),
            width: 54,
            height: 54,
            decoration: ShapeDecoration(
              color: selected ? p.lime : p.fill,
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(18),
                side: selected
                    ? BorderSide(color: p.forest, width: 2)
                    : BorderSide.none,
              ),
            ),
            child: Icon(icon, size: 30, color: selected ? p.forest : p.label2),
          ),
        ),
      ),
    );
  }
}

class _DeleteLogButton extends StatelessWidget {
  const _DeleteLogButton({required this.log});

  final DailyLog log;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return TextButton.icon(
      style: TextButton.styleFrom(foregroundColor: scheme.error),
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
