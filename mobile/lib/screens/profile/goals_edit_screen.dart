import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../app/theme.dart';
import '../../core/date_utils.dart';
import '../../models/daily_goals.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/surface.dart';
import '../../widgets/goal_stepper.dart';
import '../../widgets/state_views.dart';

/// Ubah target harian (PRD FR-9.1). Disimpan ke SharedPreferences dan
/// disinkron ke server lewat SettingsProvider.
class GoalsEditScreen extends StatefulWidget {
  const GoalsEditScreen({super.key});

  @override
  State<GoalsEditScreen> createState() => _GoalsEditScreenState();
}

class _GoalsEditScreenState extends State<GoalsEditScreen> {
  late DailyGoals _goals = context.read<SettingsProvider>().dailyGoals;
  bool _saving = false;

  Future<void> _save() async {
    setState(() => _saving = true);
    final synced = await context.read<SettingsProvider>().setDailyGoals(_goals);
    if (!mounted) return;
    setState(() => _saving = false);
    showMessage(
      context,
      synced
          ? 'Target harian disimpan.'
          : 'Target disimpan di HP. Akan disinkron saat online.',
    );
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return AppPage(
      appBar: AppBar(title: const Text('Target harian')),
      body: ListView(
        padding: pagePadding(context, hasAppBar: true),
        children: [
          GoalStepper(
            color: p.steps,
            icon: Icons.directions_walk_rounded,
            label: 'Langkah',
            value: _goals.steps,
            display: '${thousands(_goals.steps)} langkah',
            step: 500,
            min: 1000,
            max: 30000,
            onChanged: (v) =>
                setState(() => _goals = _goals.copyWith(steps: v)),
          ),
          GoalStepper(
            color: p.water,
            icon: Icons.water_drop_rounded,
            label: 'Minum air',
            value: _goals.waterMl,
            display: '${thousands(_goals.waterMl)} ml',
            step: 250,
            min: 1000,
            max: 5000,
            onChanged: (v) =>
                setState(() => _goals = _goals.copyWith(waterMl: v)),
          ),
          GoalStepper(
            color: p.sleep,
            icon: Icons.bedtime_rounded,
            label: 'Tidur',
            value: _goals.sleepMinutes,
            display: sleepDuration(_goals.sleepMinutes),
            step: 30,
            min: 300,
            max: 720,
            onChanged: (v) =>
                setState(() => _goals = _goals.copyWith(sleepMinutes: v)),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => setState(() => _goals = const DailyGoals()),
            child: const Text('Kembalikan ke nilai awal'),
          ),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: const Text('Simpan target'),
          ),
        ],
      ),
    );
  }
}
