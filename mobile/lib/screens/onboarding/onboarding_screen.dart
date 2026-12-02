import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/permission_service.dart';
import '../../models/app_user.dart';
import '../../models/daily_goals.dart';
import '../../providers/auth_provider.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/medical_disclaimer.dart';

/// S3 Onboarding 3 langkah (PRD FR-1.4):
/// 1. data dasar → server (`PUT /api/me`),
/// 2. target harian → SharedPreferences `daily_goals`,
/// 3. izin notifikasi & sensor aktivitas.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const _titles = ['Data dasar', 'Target harian', 'Izin aplikasi'];

  int _step = 0;
  bool _forward = true;

  // Nilai form disimpan di sini agar tidak hilang saat user kembali.
  final _basicFormKey = GlobalKey<FormState>();
  final _heightController = TextEditingController();
  final _weightController = TextEditingController();
  DateTime? _birthDate;
  Gender? _gender;
  late DailyGoals _goals = context.read<SettingsProvider>().dailyGoals;

  @override
  void initState() {
    super.initState();
    // Isi ulang dari profil jika user sempat keluar di tengah onboarding.
    final user = context.read<AuthProvider>().user;
    _birthDate = user?.birthDate;
    _gender = user?.gender;
    if (user?.heightCm != null) _heightController.text = '${user!.heightCm}';
    if (user?.initialWeightKg != null) {
      _weightController.text = _formatWeight(user!.initialWeightKg!);
    }
  }

  @override
  void dispose() {
    _heightController.dispose();
    _weightController.dispose();
    super.dispose();
  }

  void _goTo(int step) => setState(() {
    _forward = step > _step;
    _step = step;
  });

  Future<void> _submitBasic() async {
    final auth = context.read<AuthProvider>();
    auth.clearError();
    if (!_basicFormKey.currentState!.validate()) return;

    final saved = await auth.saveBasicProfile(
      birthDate: _birthDate!,
      gender: _gender!,
      heightCm: int.parse(_heightController.text.trim()),
      weightKg: _parseWeight(_weightController.text),
    );
    if (saved && mounted) _goTo(1);
  }

  Future<void> _submitGoals() async {
    await context.read<SettingsProvider>().setDailyGoals(_goals);
    if (mounted) _goTo(2);
  }

  Future<void> _finish() => context.read<AuthProvider>().completeOnboarding();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return PopScope(
      // Tombol kembali Android: mundur satu langkah, bukan keluar aplikasi.
      canPop: _step == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _goTo(_step - 1);
      },
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          leading: _step == 0
              ? null
              : IconButton(
                  tooltip: 'Kembali',
                  icon: const Icon(Icons.arrow_back_rounded),
                  onPressed: () => _goTo(_step - 1),
                ),
          title: Text(_titles[_step]),
        ),
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
                child: _StepProgress(step: _step, total: _titles.length),
              ),
              Expanded(
                child: AnimatedSwitcher(
                  duration: reduceMotion
                      ? Duration.zero
                      : const Duration(milliseconds: 300),
                  reverseDuration: reduceMotion
                      ? Duration.zero
                      : const Duration(milliseconds: 150),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder: (child, animation) => FadeTransition(
                    opacity: animation,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: Offset(_forward ? 0.08 : -0.08, 0),
                        end: Offset.zero,
                      ).animate(animation),
                      child: child,
                    ),
                  ),
                  child: KeyedSubtree(
                    key: ValueKey(_step),
                    child: switch (_step) {
                      0 => _BasicStep(
                        formKey: _basicFormKey,
                        heightController: _heightController,
                        weightController: _weightController,
                        birthDate: _birthDate,
                        gender: _gender,
                        onBirthDateChanged: (d) =>
                            setState(() => _birthDate = d),
                        onGenderChanged: (g) => setState(() => _gender = g),
                        onSubmit: _submitBasic,
                      ),
                      1 => _GoalsStep(
                        goals: _goals,
                        onChanged: (g) => setState(() => _goals = g),
                        onSubmit: _submitGoals,
                        onSkip: () {
                          _goals = const DailyGoals();
                          _submitGoals();
                        },
                      ),
                      _ => _PermissionStep(onFinish: _finish),
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
        backgroundColor: theme.scaffoldBackgroundColor,
      ),
    );
  }

  static double? _parseWeight(String text) {
    final value = text.trim().replaceAll(',', '.');
    return value.isEmpty ? null : double.tryParse(value);
  }

  static String _formatWeight(double kg) =>
      kg == kg.roundToDouble() ? kg.toStringAsFixed(0) : '$kg';
}

/// Indikator "Langkah X dari 3" + bar progres (skill ui-ux-pro-max:
/// tampilkan progres untuk proses multi-langkah).
class _StepProgress extends StatelessWidget {
  const _StepProgress({required this.step, required this.total});

  final int step;
  final int total;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Langkah ${step + 1} dari $total',
          style: theme.textTheme.labelLarge?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 8),
        TweenAnimationBuilder<double>(
          tween: Tween(end: (step + 1) / total),
          duration: reduceMotion
              ? Duration.zero
              : const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
          builder: (context, value, _) => ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: value,
              minHeight: 8,
              semanticsLabel:
                  'Progres onboarding, langkah ${step + 1} dari $total',
            ),
          ),
        ),
      ],
    );
  }
}

/// Kerangka setiap langkah: isi bisa di-scroll, tombol tetap di bawah.
class _StepLayout extends StatelessWidget {
  const _StepLayout({
    required this.title,
    required this.subtitle,
    required this.children,
    required this.actions,
  });

  final String title;
  final String subtitle;
  final List<Widget> children;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
            children: [
              Text(title, style: theme.textTheme.headlineSmall),
              const SizedBox(height: 8),
              Text(
                subtitle,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 24),
              ...children,
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: actions,
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Langkah 1: data dasar
// ---------------------------------------------------------------------------

class _BasicStep extends StatelessWidget {
  const _BasicStep({
    required this.formKey,
    required this.heightController,
    required this.weightController,
    required this.birthDate,
    required this.gender,
    required this.onBirthDateChanged,
    required this.onGenderChanged,
    required this.onSubmit,
  });

  final GlobalKey<FormState> formKey;
  final TextEditingController heightController;
  final TextEditingController weightController;
  final DateTime? birthDate;
  final Gender? gender;
  final ValueChanged<DateTime> onBirthDateChanged;
  final ValueChanged<Gender> onGenderChanged;
  final VoidCallback onSubmit;

  Future<DateTime?> _pickBirthDate(BuildContext context) {
    final now = DateTime.now();
    return showDatePicker(
      context: context,
      initialDate: birthDate ?? DateTime(now.year - 25),
      firstDate: DateTime(1900),
      lastDate: now,
      helpText: 'Pilih tanggal lahir',
      initialEntryMode: DatePickerEntryMode.calendarOnly,
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final localizations = MaterialLocalizations.of(context);

    return Form(
      key: formKey,
      child: _StepLayout(
        title: 'Kenalan dulu, yuk',
        subtitle:
            'Data ini dipakai untuk menghitung target yang pas untukmu. '
            'Bisa diubah nanti di Profil.',
        actions: [
          if (auth.errorMessage != null) ...[
            Text(
              auth.errorMessage!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
            const SizedBox(height: 8),
          ],
          FilledButton(
            onPressed: auth.isBusy ? null : onSubmit,
            child: auth.isBusy
                ? const SizedBox.square(
                    dimension: 24,
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  )
                : const Text('Lanjut'),
          ),
        ],
        children: [
          _FieldLabel('Tanggal lahir'),
          FormField<DateTime>(
            initialValue: birthDate,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            validator: (value) =>
                value == null ? 'Tanggal lahir wajib diisi.' : null,
            builder: (field) => InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () async {
                final picked = await _pickBirthDate(context);
                if (picked == null) return;
                onBirthDateChanged(picked);
                field.didChange(picked);
              },
              child: InputDecorator(
                decoration: InputDecoration(
                  hintText: 'Pilih tanggal',
                  errorText: field.errorText,
                  suffixIcon: const Icon(Icons.calendar_month_rounded),
                ),
                isEmpty: birthDate == null,
                child: birthDate == null
                    ? null
                    : Text(localizations.formatFullDate(birthDate!)),
              ),
            ),
          ),
          const SizedBox(height: 20),
          _FieldLabel('Jenis kelamin'),
          FormField<Gender>(
            initialValue: gender,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            validator: (value) => value == null ? 'Pilih jenis kelamin.' : null,
            builder: (field) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<Gender>(
                    segments: [
                      for (final g in Gender.values)
                        ButtonSegment(value: g, label: Text(g.label)),
                    ],
                    selected: {?gender},
                    emptySelectionAllowed: true,
                    showSelectedIcon: false,
                    style: const ButtonStyle(
                      minimumSize: WidgetStatePropertyAll(Size(0, 48)),
                    ),
                    onSelectionChanged: (selection) {
                      if (selection.isEmpty) return;
                      onGenderChanged(selection.first);
                      field.didChange(selection.first);
                    },
                  ),
                ),
                if (field.errorText != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8, left: 12),
                    child: Text(
                      field.errorText!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                        fontSize: 13,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          _FieldLabel('Tinggi badan (cm)'),
          TextFormField(
            controller: heightController,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.next,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(
              hintText: 'Contoh: 165',
              suffixText: 'cm',
            ),
            validator: (value) {
              final cm = int.tryParse(value?.trim() ?? '');
              if (cm == null) return 'Tinggi badan wajib diisi.';
              if (cm < 50 || cm > 250) return 'Isi antara 50–250 cm.';
              return null;
            },
          ),
          const SizedBox(height: 20),
          _FieldLabel('Berat badan (kg) — opsional'),
          TextFormField(
            controller: weightController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textInputAction: TextInputAction.done,
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
            ],
            decoration: const InputDecoration(
              hintText: 'Contoh: 60',
              suffixText: 'kg',
            ),
            validator: (value) {
              final text = value?.trim().replaceAll(',', '.') ?? '';
              if (text.isEmpty) return null;
              final kg = double.tryParse(text);
              if (kg == null || kg < 20 || kg > 300) {
                return 'Isi antara 20–300 kg.';
              }
              return null;
            },
            onFieldSubmitted: (_) => onSubmit(),
          ),
        ],
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(text, style: Theme.of(context).textTheme.titleMedium),
  );
}

// ---------------------------------------------------------------------------
// Langkah 2: target harian
// ---------------------------------------------------------------------------

class _GoalsStep extends StatelessWidget {
  const _GoalsStep({
    required this.goals,
    required this.onChanged,
    required this.onSubmit,
    required this.onSkip,
  });

  final DailyGoals goals;
  final ValueChanged<DailyGoals> onChanged;
  final VoidCallback onSubmit;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    return _StepLayout(
      title: 'Atur target harian',
      subtitle:
          'Target ini dipakai untuk menghitung Skor Sehat. Nilai awal sudah '
          'sesuai saran umum.',
      actions: [
        FilledButton(onPressed: onSubmit, child: const Text('Lanjut')),
        const SizedBox(height: 8),
        TextButton(
          onPressed: onSkip,
          child: const Text('Lewati, pakai nilai awal'),
        ),
      ],
      children: [
        _GoalStepper(
          icon: Icons.directions_walk_rounded,
          label: 'Langkah',
          value: goals.steps,
          display: '${_thousands(goals.steps)} langkah',
          step: 500,
          min: 1000,
          max: 30000,
          onChanged: (v) => onChanged(goals.copyWith(steps: v)),
        ),
        _GoalStepper(
          icon: Icons.water_drop_rounded,
          label: 'Minum air',
          value: goals.waterMl,
          display: '${_thousands(goals.waterMl)} ml',
          step: 250,
          min: 1000,
          max: 5000,
          onChanged: (v) => onChanged(goals.copyWith(waterMl: v)),
        ),
        _GoalStepper(
          icon: Icons.bedtime_rounded,
          label: 'Tidur',
          value: goals.sleepMinutes,
          display: _sleep(goals.sleepMinutes),
          step: 30,
          min: 300,
          max: 720,
          onChanged: (v) => onChanged(goals.copyWith(sleepMinutes: v)),
        ),
      ],
    );
  }

  static String _thousands(int value) => value.toString().replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => '.',
  );

  static String _sleep(int minutes) {
    final h = minutes ~/ 60;
    final m = minutes % 60;
    return m == 0 ? '$h jam' : '$h jam $m menit';
  }
}

/// Baris target dengan tombol − / + berukuran 48 dp (ramah orang tua,
/// lebih mudah daripada slider).
class _GoalStepper extends StatelessWidget {
  const _GoalStepper({
    required this.icon,
    required this.label,
    required this.value,
    required this.display,
    required this.step,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final IconData icon;
  final String label;
  final int value;
  final String display;
  final int step;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(icon, color: scheme.primary, size: 28),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    Semantics(
                      liveRegion: true,
                      child: Text(display, style: theme.textTheme.titleMedium),
                    ),
                  ],
                ),
              ),
              IconButton.outlined(
                tooltip: 'Kurangi $label',
                onPressed: value - step >= min
                    ? () => onChanged(value - step)
                    : null,
                icon: const Icon(Icons.remove_rounded),
              ),
              const SizedBox(width: 8),
              IconButton.filledTonal(
                tooltip: 'Tambah $label',
                onPressed: value + step <= max
                    ? () => onChanged(value + step)
                    : null,
                icon: const Icon(Icons.add_rounded),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Langkah 3: izin
// ---------------------------------------------------------------------------

class _PermissionStep extends StatefulWidget {
  const _PermissionStep({required this.onFinish});

  final Future<void> Function() onFinish;

  @override
  State<_PermissionStep> createState() => _PermissionStepState();
}

class _PermissionStepState extends State<_PermissionStep> {
  final Map<AppPermission, bool?> _granted = {};
  bool _finishing = false;

  @override
  void initState() {
    super.initState();
    _loadStatus();
  }

  Future<void> _loadStatus() async {
    final service = context.read<PermissionService>();
    for (final p in AppPermission.values) {
      final granted = await service.isGranted(p);
      if (!mounted) return;
      setState(() => _granted[p] = granted);
    }
  }

  Future<void> _request(AppPermission permission) async {
    final granted = await context.read<PermissionService>().request(permission);
    if (mounted) setState(() => _granted[permission] = granted);
  }

  Future<void> _finish() async {
    setState(() => _finishing = true);
    await widget.onFinish();
    if (mounted) setState(() => _finishing = false);
  }

  @override
  Widget build(BuildContext context) {
    return _StepLayout(
      title: 'Izinkan pengingat',
      subtitle:
          'Izin ini opsional dan bisa diubah kapan saja di pengaturan HP.',
      actions: [
        FilledButton(
          onPressed: _finishing ? null : _finish,
          child: const Text('Mulai pakai Healthify'),
        ),
      ],
      children: [
        _PermissionCard(
          icon: Icons.notifications_active_rounded,
          title: 'Notifikasi',
          description:
              'Untuk pengingat minum obat & air, serta colek dari teman.',
          granted: _granted[AppPermission.notification],
          onRequest: () => _request(AppPermission.notification),
        ),
        _PermissionCard(
          icon: Icons.directions_walk_rounded,
          title: 'Aktivitas fisik',
          description: 'Untuk menghitung langkah otomatis dari sensor HP.',
          granted: _granted[AppPermission.activityRecognition],
          onRequest: () => _request(AppPermission.activityRecognition),
        ),
        const SizedBox(height: 8),
        const Card(
          child: Padding(
            padding: EdgeInsets.all(16),
            child: MedicalDisclaimer(),
          ),
        ),
      ],
    );
  }
}

class _PermissionCard extends StatelessWidget {
  const _PermissionCard({
    required this.icon,
    required this.title,
    required this.description,
    required this.granted,
    required this.onRequest,
  });

  final IconData icon;
  final String title;
  final String description;
  final bool? granted;
  final VoidCallback onRequest;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, color: scheme.primary, size: 28),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(title, style: theme.textTheme.titleMedium),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                description,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 12),
              if (granted ?? false)
                Row(
                  children: [
                    Icon(Icons.check_circle_rounded, color: scheme.tertiary),
                    const SizedBox(width: 8),
                    Text(
                      'Sudah diizinkan',
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: scheme.tertiary,
                      ),
                    ),
                  ],
                )
              else
                OutlinedButton(
                  onPressed: granted == null ? null : onRequest,
                  child: const Text('Izinkan'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
