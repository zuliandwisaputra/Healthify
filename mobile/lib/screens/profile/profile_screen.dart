import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../app/router.dart';
import '../../models/app_user.dart';
import '../../models/daily_goals.dart';
import '../../providers/auth_provider.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/medical_disclaimer.dart';

/// S14 Profil & Pengaturan (versi Fase 1: tema, data lokal, logout).
/// Ubah profil & target menyusul di Fase 2, Mode Puasa di Fase 6.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  Future<void> _confirmLogout(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Keluar dari Healthify?'),
        content: const Text(
          'Data lokal di HP ini (token, profil, target) akan dihapus. '
          'Data di server tetap aman.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
    if ((ok ?? false) && context.mounted) {
      await context.read<AuthProvider>().logout();
    }
  }

  Future<void> _confirmReset(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reset pengaturan?'),
        content: const Text('Tema kembali mengikuti pengaturan HP.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Reset'),
          ),
        ],
      ),
    );
    if ((ok ?? false) && context.mounted) {
      await context.read<SettingsProvider>().resetSettings();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final auth = context.watch<AuthProvider>();
    final settings = context.watch<SettingsProvider>();
    final user = auth.user;

    return Scaffold(
      appBar: AppBar(title: const Text('Profil')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          if (user != null) _ProfileCard(user: user),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => context.goNamed(AppRoutes.profileEditName),
            icon: const Icon(Icons.edit_rounded),
            label: const Text('Ubah profil'),
          ),
          const SizedBox(height: 24),
          const _SectionTitle('Tampilan'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Tema', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<ThemeMode>(
                      segments: const [
                        ButtonSegment(
                          value: ThemeMode.system,
                          label: Text('Sistem'),
                          icon: Icon(Icons.brightness_auto_rounded),
                        ),
                        ButtonSegment(
                          value: ThemeMode.light,
                          label: Text('Terang'),
                          icon: Icon(Icons.light_mode_rounded),
                        ),
                        ButtonSegment(
                          value: ThemeMode.dark,
                          label: Text('Gelap'),
                          icon: Icon(Icons.dark_mode_rounded),
                        ),
                      ],
                      selected: {settings.themeMode},
                      showSelectedIcon: false,
                      style: const ButtonStyle(
                        minimumSize: WidgetStatePropertyAll(Size(0, 48)),
                      ),
                      // SharedPreferences: tema langsung disimpan saat dipilih.
                      onSelectionChanged: (s) => context
                          .read<SettingsProvider>()
                          .setThemeMode(s.first),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              const Expanded(child: _SectionTitle('Target harian')),
              TextButton(
                onPressed: () => context.goNamed(AppRoutes.goalsName),
                child: const Text('Ubah'),
              ),
            ],
          ),
          _GoalsCard(goals: settings.dailyGoals),
          const SizedBox(height: 24),
          const _SectionTitle('Lainnya'),
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                ListTile(
                  minTileHeight: 56,
                  leading: Icon(
                    Icons.emergency_rounded,
                    color: theme.colorScheme.error,
                  ),
                  title: const Text('Kartu Darurat'),
                  subtitle: const Text('Golongan darah, alergi, kontak'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.goNamed(AppRoutes.emergencyName),
                ),
                const Divider(height: 1),
                ExpansionTile(
                  leading: const Icon(Icons.storage_rounded),
                  title: const Text('Data lokal di HP ini'),
                  subtitle: Text(
                    '${settings.storedKeys.length} item tersimpan',
                  ),
                  childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  expandedCrossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final key in settings.storedKeys)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            Icon(
                              Icons.key_rounded,
                              size: 18,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: 8),
                            Text(key, style: theme.textTheme.bodyMedium),
                          ],
                        ),
                      ),
                  ],
                ),
                const Divider(height: 1),
                ListTile(
                  minTileHeight: 56,
                  leading: const Icon(Icons.wifi_tethering_rounded),
                  title: const Text('Cek koneksi server'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.goNamed(AppRoutes.serverCheck),
                ),
                const Divider(height: 1),
                ListTile(
                  minTileHeight: 56,
                  leading: const Icon(Icons.restart_alt_rounded),
                  title: const Text('Reset pengaturan'),
                  onTap: () => _confirmReset(context),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: theme.colorScheme.error,
              side: BorderSide(color: theme.colorScheme.error),
            ),
            onPressed: auth.isBusy ? null : () => _confirmLogout(context),
            icon: auth.isBusy
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.logout_rounded),
            label: const Text('Keluar'),
          ),
          const SizedBox(height: 24),
          const MedicalDisclaimer(),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 4, bottom: 8),
    child: Text(text, style: Theme.of(context).textTheme.titleMedium),
  );
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({required this.user});

  final AppUser user;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final localizations = MaterialLocalizations.of(context);
    final details = [
      if (user.gender != null) user.gender!.label,
      if (user.heightCm != null) '${user.heightCm} cm',
      if (user.initialWeightKg != null)
        '${user.initialWeightKg!.toStringAsFixed(user.initialWeightKg! % 1 == 0 ? 0 : 1)} kg',
      if (user.birthDate != null)
        'Lahir ${localizations.formatMediumDate(user.birthDate!)}',
    ];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            CircleAvatar(
              radius: 32,
              backgroundColor: scheme.primaryContainer,
              foregroundImage: user.avatarUrl == null
                  ? null
                  : NetworkImage(user.avatarUrl!),
              child: Text(
                user.name.isEmpty ? '?' : user.name[0].toUpperCase(),
                style: theme.textTheme.titleLarge?.copyWith(
                  color: scheme.onPrimaryContainer,
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(user.name, style: theme.textTheme.titleLarge),
                  Text(
                    user.email,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  if (details.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      details.join(' · '),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GoalsCard extends StatelessWidget {
  const _GoalsCard({required this.goals});

  final DailyGoals goals;

  @override
  Widget build(BuildContext context) {
    final sleepH = goals.sleepMinutes ~/ 60;
    final sleepM = goals.sleepMinutes % 60;
    return Card(
      child: Column(
        children: [
          _GoalRow(
            icon: Icons.directions_walk_rounded,
            label: 'Langkah',
            value: '${goals.steps} langkah',
          ),
          _GoalRow(
            icon: Icons.water_drop_rounded,
            label: 'Minum air',
            value: '${goals.waterMl} ml',
          ),
          _GoalRow(
            icon: Icons.bedtime_rounded,
            label: 'Tidur',
            value: sleepM == 0 ? '$sleepH jam' : '$sleepH jam $sleepM menit',
          ),
        ],
      ),
    );
  }
}

class _GoalRow extends StatelessWidget {
  const _GoalRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => ListTile(
    minTileHeight: 56,
    leading: Icon(icon, color: Theme.of(context).colorScheme.primary),
    title: Text(label),
    trailing: Text(value, style: Theme.of(context).textTheme.titleMedium),
  );
}
