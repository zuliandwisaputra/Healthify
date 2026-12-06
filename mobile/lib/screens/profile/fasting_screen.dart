import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../app/theme.dart';
import '../../core/date_utils.dart';
import '../../models/fasting_mode.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/state_views.dart';
import '../../widgets/surface.dart';

/// Mode Puasa (PRD M7, FR-7.2–7.3): atur jam sahur & berbuka. Disimpan ke
/// SharedPreferences dan disinkron ke server lewat SettingsProvider, agar
/// pengingat minum (N3) hanya dikirim antara berbuka dan sahur.
class FastingScreen extends StatefulWidget {
  const FastingScreen({super.key});

  @override
  State<FastingScreen> createState() => _FastingScreenState();
}

class _FastingScreenState extends State<FastingScreen> {
  late FastingMode _mode = context.read<SettingsProvider>().fastingMode;
  bool _saving = false;

  bool get _sameTime => _mode.sahur == _mode.iftar;

  Future<void> _pick({required bool sahur}) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: sahur ? _mode.sahur : _mode.iftar,
      helpText: sahur ? 'Jam sahur' : 'Jam berbuka',
    );
    if (picked == null) return;
    setState(
      () => _mode = sahur
          ? _mode.copyWith(sahur: picked)
          : _mode.copyWith(iftar: picked),
    );
  }

  Future<void> _save() async {
    final settings = context.read<SettingsProvider>();
    final changed = _mode != settings.fastingMode;
    setState(() => _saving = true);
    final synced = await settings.setFastingMode(_mode);
    if (!mounted) return;
    setState(() => _saving = false);
    if (changed) {
      showMessage(
        context,
        !synced
            ? 'Disimpan di HP. Akan disinkron saat online.'
            : _mode.enabled
            ? 'Mode Puasa aktif. Pengingat minum ikut jam berbuka–sahur.'
            : 'Mode Puasa dimatikan.',
      );
    }
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    final goalMl = context.select<SettingsProvider, int>(
      (s) => s.dailyGoals.waterMl,
    );

    return AppPage(
      appBar: AppBar(title: const Text('Mode Puasa')),
      body: ListView(
        padding: pagePadding(context, hasAppBar: true),
        children: [
          AppCard(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: SwitchListTile(
              value: _mode.enabled,
              onChanged: (v) =>
                  setState(() => _mode = _mode.copyWith(enabled: v)),
              secondary: TintIcon(icon: Icons.nightlight_round, color: p.sleep),
              title: Text('Mode Puasa', style: theme.textTheme.titleMedium),
              subtitle: Text(
                'Pengingat minum pindah ke jam berbuka sampai sahur.',
                style: theme.textTheme.bodySmall,
              ),
            ),
          ),
          const SectionHeader('Jadwal'),
          Row(
            children: [
              Expanded(
                child: _TimeTile(
                  icon: Icons.restaurant_rounded,
                  label: 'Berbuka',
                  value: _mode.iftar,
                  onTap: () => _pick(sahur: false),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _TimeTile(
                  icon: Icons.wb_twilight_rounded,
                  label: 'Sahur',
                  value: _mode.sahur,
                  onTap: () => _pick(sahur: true),
                ),
              ),
            ],
          ),
          if (_sameTime) ...[
            const SizedBox(height: 8),
            Text(
              'Jam sahur dan berbuka tidak boleh sama.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
          ],
          const SectionHeader('Minum air saat puasa'),
          _WaterPlan(mode: _mode, goalMl: goalMl, dimmed: !_mode.enabled),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _saving || _sameTime ? null : _save,
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
  }
}

/// Pembagian target air ke rentang berbuka–sahur (FR-7.2) + jam pengingat.
class _WaterPlan extends StatelessWidget {
  const _WaterPlan({
    required this.mode,
    required this.goalMl,
    required this.dimmed,
  });

  final FastingMode mode;
  final int goalMl;
  final bool dimmed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    final count = mode.reminderCount;
    final window = mode.drinkingWindow;
    final start = DateTime(2000, 1, 1, mode.iftar.hour, mode.iftar.minute);
    final slots = [
      for (var i = 0; i < count; i++)
        TimeOfDay.fromDateTime(start.add(FastingMode.reminderInterval * i)),
    ];

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              TintIcon(icon: Icons.water_drop_rounded, color: p.water),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  '±${thousands(mode.waterPerReminder(goalMl))} ml '
                  'tiap 2 jam',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Target ${thousands(goalMl)} ml dibagi ke $count kali minum '
            'selama ${sleepDuration(window.inMinutes)}, dari '
            '${clockLabel(mode.iftar)} sampai ${clockLabel(mode.sahur)}.',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 12),
          Text('Jam pengingat', style: theme.textTheme.labelMedium),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final slot in slots)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: ShapeDecoration(
                    color: p.tint(p.water),
                    shape: const StadiumBorder(),
                  ),
                  child: Text(
                    clockLabel(slot),
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: p.waterText,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
            ],
          ),
          if (dimmed) ...[
            const SizedBox(height: 12),
            Text(
              'Aktifkan Mode Puasa agar jadwal ini dipakai. Saat nonaktif, '
              'pengingat minum dikirim tiap 2 jam di jam bangun.',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ],
      ),
    );
  }
}

class _TimeTile extends StatelessWidget {
  const _TimeTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final TimeOfDay value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    return Semantics(
      button: true,
      label: 'Jam $label: ${clockLabel(value)}. Ketuk untuk mengubah.',
      excludeSemantics: true,
      child: Material(
        color: p.card,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(AppTheme.radius),
          side: BorderSide(color: p.separator),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Row(
              children: [
                Icon(icon, size: 22, color: p.sleep),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label, style: theme.textTheme.bodySmall),
                      Text(
                        clockLabel(value),
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.edit_rounded, size: 18, color: p.label2),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
