import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../app/router.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/brand_mark.dart';
import '../../widgets/medical_disclaimer.dart';

/// S2 Login: satu tombol "Masuk dengan Google" (PRD FR-1.1).
class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // Provider: layar membaca state dari AuthProvider dan ikut rebuild
    // saat isBusy / errorMessage berubah.
    final auth = context.watch<AuthProvider>();

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const BrandHeader(subtitle: 'Sehat bareng orang terdekat'),
                  const SizedBox(height: 32),
                  const _Benefit(
                    icon: Icons.monitor_heart_rounded,
                    title: 'Satu Skor Sehat harian',
                    text:
                        'Langkah, air, tidur, mood, dan obat jadi satu angka.',
                  ),
                  const _Benefit(
                    icon: Icons.groups_rounded,
                    title: 'Health Circle',
                    text: 'Saling menyemangati bersama keluarga dan teman.',
                  ),
                  const _Benefit(
                    icon: Icons.medication_rounded,
                    title: 'Pengingat obat + pendamping',
                    text: 'Keluarga diberi tahu jika obat terlewat.',
                  ),
                  const SizedBox(height: 24),
                  if (auth.errorMessage != null) ...[
                    _ErrorBanner(message: auth.errorMessage!),
                    const SizedBox(height: 8),
                    // Bantu diagnosis: lihat alamat server & tes koneksi.
                    TextButton.icon(
                      onPressed: () =>
                          context.push(AppRoutes.serverCheckPublic),
                      icon: const Icon(Icons.wifi_tethering_rounded),
                      label: const Text('Cek koneksi server'),
                    ),
                    const SizedBox(height: 8),
                  ],
                  FilledButton.icon(
                    onPressed: auth.isBusy
                        ? null
                        : () => context.read<AuthProvider>().signInWithGoogle(),
                    icon: auth.isBusy
                        ? const SizedBox.square(
                            dimension: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.login_rounded),
                    label: Text(
                      auth.isBusy ? 'Sedang masuk…' : 'Masuk dengan Google',
                    ),
                  ),
                  const SizedBox(height: 24),
                  const MedicalDisclaimer(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Benefit extends StatelessWidget {
  const _Benefit({required this.icon, required this.title, required this.text});

  final IconData icon;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: scheme.primaryContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: scheme.onPrimaryContainer),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.titleMedium),
                const SizedBox(height: 2),
                Text(
                  text,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: scheme.errorContainer,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(Icons.error_outline_rounded, color: scheme.onErrorContainer),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: TextStyle(color: scheme.onErrorContainer),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
