import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/date_utils.dart';
import '../../models/app_user.dart';
import '../../providers/auth_provider.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/surface.dart';
import '../../widgets/medical_disclaimer.dart';
import '../../widgets/user_avatar.dart';

/// S14 Profil & Pengaturan: identitas, tema, target harian, Mode Puasa,
/// data lokal, logout.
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
    final p = AppPalette.of(context);
    final auth = context.watch<AuthProvider>();
    final settings = context.watch<SettingsProvider>();
    final user = auth.user;
    final goals = settings.dailyGoals;
    final fasting = settings.fastingMode;
    final error = theme.colorScheme.error;

    final padding = bodyPadding(context);
    return AppPage(
      headerStatusBar: true,
      body: ListView(
        padding: EdgeInsets.only(bottom: padding.bottom),
        children: [
          LeafHeader(
            child: user == null
                ? const HeaderBar(title: 'Profil')
                : _ProfileHeader(user: user),
          ),
          Padding(
            padding: padding.copyWith(top: 0, bottom: 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SectionHeader('Tema'),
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
                    onSelectionChanged: (s) =>
                        context.read<SettingsProvider>().setThemeMode(s.first),
                  ),
                ),
                SectionHeader(
                  'Target harian',
                  trailing: TextButton(
                    onPressed: () => context.goNamed(AppRoutes.goalsName),
                    child: const Text('Ubah'),
                  ),
                ),
                CardList(
                  children: [
                    ListRow(
                      leading: TintIcon(
                        icon: Icons.directions_walk_rounded,
                        color: p.steps,
                      ),
                      title: 'Langkah',
                      value: thousands(goals.steps),
                    ),
                    ListRow(
                      leading: TintIcon(
                        icon: Icons.water_drop_rounded,
                        color: p.water,
                      ),
                      title: 'Minum air',
                      value: '${thousands(goals.waterMl)} ml',
                    ),
                    ListRow(
                      leading: TintIcon(
                        icon: Icons.bedtime_rounded,
                        color: p.sleep,
                      ),
                      title: 'Tidur',
                      value: sleepDuration(goals.sleepMinutes),
                    ),
                  ],
                ),
                const SectionHeader('Puasa'),
                CardList(
                  children: [
                    ListRow(
                      leading: TintIcon(
                        icon: Icons.nightlight_round,
                        color: p.sleep,
                      ),
                      title: 'Mode Puasa',
                      // SharedPreferences: status dibaca dari `fasting_mode`.
                      subtitle: fasting.enabled
                          ? 'Aktif · berbuka ${clockLabel(fasting.iftar)}, '
                                'sahur ${clockLabel(fasting.sahur)}'
                          : 'Nonaktif',
                      onTap: () => context.goNamed(AppRoutes.fastingName),
                    ),
                  ],
                ),
                const SectionHeader('Lainnya'),
                CardList(
                  children: [
                    ListRow(
                      leading: TintIcon(
                        icon: Icons.emergency_rounded,
                        color: p.med,
                      ),
                      title: 'Kartu Darurat',
                      subtitle: 'Golongan darah, alergi, kontak',
                      onTap: () => context.goNamed(AppRoutes.emergencyName),
                    ),
                    Theme(
                      // ExpansionTile tanpa garis atas/bawah bawaan.
                      data: theme.copyWith(dividerColor: Colors.transparent),
                      child: ExpansionTile(
                        tilePadding: const EdgeInsets.fromLTRB(14, 4, 12, 4),
                        leading: TintIcon(
                          icon: Icons.storage_rounded,
                          color: p.label2,
                        ),
                        title: Text(
                          'Data lokal di HP ini',
                          style: theme.textTheme.titleMedium,
                        ),
                        subtitle: Text(
                          '${settings.storedKeys.length} item tersimpan',
                          style: theme.textTheme.bodySmall,
                        ),
                        iconColor: p.label2,
                        collapsedIconColor: p.label2,
                        childrenPadding: const EdgeInsets.fromLTRB(
                          72,
                          0,
                          16,
                          12,
                        ),
                        expandedCrossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final key in settings.storedKeys)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 3),
                              child: Text(
                                key,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: p.label2,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    ListRow(
                      leading: TintIcon(
                        icon: Icons.wifi_tethering_rounded,
                        color: p.water,
                      ),
                      title: 'Cek koneksi server',
                      onTap: () => context.goNamed(AppRoutes.serverCheck),
                    ),
                    ListRow(
                      leading: TintIcon(
                        icon: Icons.restart_alt_rounded,
                        color: p.label2,
                      ),
                      title: 'Reset pengaturan',
                      chevron: false,
                      onTap: () => _confirmReset(context),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                CardList(
                  children: [
                    ListRow(
                      leading: TintIcon(
                        icon: Icons.logout_rounded,
                        color: error,
                      ),
                      title: 'Keluar',
                      titleColor: error,
                      chevron: false,
                      trailing: auth.isBusy
                          ? const SizedBox.square(
                              dimension: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : null,
                      onTap: auth.isBusy ? null : () => _confirmLogout(context),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 4),
                  child: MedicalDisclaimer(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Identitas di header hijau: foto, nama, email, tiga angka ringkas, dan
/// tombol ubah profil (lime).
class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({required this.user});

  final AppUser user;

  int? get _age {
    final b = user.birthDate;
    if (b == null) return null;
    final now = DateTime.now();
    var age = now.year - b.year;
    if (now.month < b.month || (now.month == b.month && now.day < b.day)) {
      age--;
    }
    return age;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    final weight = user.initialWeightKg;
    final stats = [
      ('Tinggi', user.heightCm == null ? '–' : '${user.heightCm}', 'cm'),
      (
        'Berat',
        weight == null
            ? '–'
            : weight
                  .toStringAsFixed(weight % 1 == 0 ? 0 : 1)
                  .replaceAll('.', ','),
        'kg',
      ),
      ('Usia', _age == null ? '–' : '$_age', 'th'),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        HeaderBar(
          leading: UserAvatar(
            name: user.name,
            imageUrl: user.avatarUrl,
            size: 60,
          ),
          eyebrow: [
            user.email,
            if (user.gender != null) user.gender!.label,
          ].join(' · '),
          title: user.name,
        ),
        const SizedBox(height: 18),
        // Tiga angka ringkas dalam kotak transparan.
        Row(
          children: [
            for (var i = 0; i < stats.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: Semantics(
                  label: '${stats[i].$1} ${stats[i].$2} ${stats[i].$3}',
                  excludeSemantics: true,
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: ShapeDecoration(
                      color: Colors.white.withValues(alpha: 0.1),
                      shape: RoundedSuperellipseBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: Column(
                      children: [
                        Text.rich(
                          TextSpan(
                            text: stats[i].$2,
                            children: [
                              if (stats[i].$2 != '–')
                                TextSpan(
                                  text: ' ${stats[i].$3}',
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    color: p.onHeader2,
                                  ),
                                ),
                            ],
                          ),
                          style: theme.textTheme.titleLarge?.copyWith(
                            color: p.onHeader,
                          ),
                        ),
                        Text(
                          stats[i].$1,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: p.onHeader2,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 14),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: p.lime,
            foregroundColor: p.onLime,
            minimumSize: const Size.fromHeight(50),
          ),
          onPressed: () => context.goNamed(AppRoutes.profileEditName),
          icon: const Icon(Icons.edit_rounded, size: 20),
          label: const Text('Ubah profil'),
        ),
      ],
    );
  }
}
