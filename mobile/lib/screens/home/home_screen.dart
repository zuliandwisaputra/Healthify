import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../widgets/coming_soon_view.dart';

/// S4 Beranda. Skor Sehat, ring metrik, dan grafik dibuat di Fase 2.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // Provider: hanya rebuild jika nama user berubah.
    final firstName = context.select<AuthProvider, String?>(
      (auth) => auth.user?.firstName,
    );
    final today = MaterialLocalizations.of(context)
        .formatFullDate(DateTime.now());

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 72,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(firstName == null ? 'Halo!' : 'Halo, $firstName!'),
            Text(
              today,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        actions: const [
          IconButton(
            tooltip: 'Kotak notifikasi (segera hadir)',
            onPressed: null,
            icon: Icon(Icons.notifications_none_rounded),
          ),
          SizedBox(width: 8),
        ],
      ),
      body: const ComingSoonView(
        icon: Icons.monitor_heart_rounded,
        title: 'Skor Sehat segera hadir',
        description:
            'Satu angka 0–100 dari langkah, air, tidur, mood, dan obat, '
            'lengkap dengan grafik 7 hari.',
      ),
    );
  }
}
