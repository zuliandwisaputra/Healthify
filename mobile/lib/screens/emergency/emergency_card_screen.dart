import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/router.dart';
import '../../core/api_client.dart';
import '../../models/emergency_card.dart';
import '../../repositories/emergency_repo.dart';
import '../../widgets/state_views.dart';
import '../../widgets/surface.dart';

/// S13 Kartu Darurat. Kartu tetap bisa dibuka saat offline karena salinannya
/// disimpan di SharedPreferences (PRD FR-8.2).
///
/// Catatan lapisan: Kartu Darurat tidak termasuk 6 ChangeNotifier PRD, jadi
/// layar ini memakai EmergencyRepository langsung (HTTP tetap di repository).
class EmergencyCardScreen extends StatefulWidget {
  const EmergencyCardScreen({super.key});

  @override
  State<EmergencyCardScreen> createState() => _EmergencyCardScreenState();
}

class _EmergencyCardScreenState extends State<EmergencyCardScreen> {
  late final EmergencyRepository _repo = context.read<EmergencyRepository>();
  // SharedPreferences: AMBIL salinan dulu agar kartu langsung tampil.
  late EmergencyCard? _card = _repo.cached;
  bool _loading = true;
  bool _fromCache = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await _repo.fetch();
      if (!mounted) return;
      setState(() {
        _card = result.card;
        _fromCache = result.fromCache;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _edit() async {
    final saved = await context.pushNamed<bool>(
      AppRoutes.emergencyEditName,
      extra: _card,
    );
    if (saved ?? false) {
      setState(() {
        _card = _repo.cached;
        _fromCache = false;
      });
    }
  }

  Future<void> _delete() async {
    final ok = await confirmDestructive(
      context,
      title: 'Hapus Kartu Darurat?',
      message:
          'Golongan darah, alergi, kondisi, dan kontak darurat akan dihapus '
          'dari server dan HP ini.',
      confirmLabel: 'Hapus kartu',
    );
    if (!ok || !mounted) return;
    try {
      await _repo.delete();
      if (!mounted) return;
      setState(() => _card = null);
      showMessage(context, 'Kartu Darurat dihapus.');
    } on ApiException catch (e) {
      if (mounted) showMessage(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final card = _card;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Kartu Darurat'),
        actions: [
          if (card != null && !_fromCache) ...[
            IconButton(
              tooltip: 'Ubah kartu',
              onPressed: _edit,
              icon: const Icon(Icons.edit_rounded),
            ),
            IconButton(
              tooltip: 'Hapus kartu',
              onPressed: _delete,
              icon: const Icon(Icons.delete_outline_rounded),
            ),
          ],
        ],
      ),
      body: switch (card) {
        null when _loading => const LoadingView(message: 'Memuat kartu…'),
        null when _error != null => ErrorView(message: _error!, onRetry: _load),
        null => EmptyView(
          icon: Icons.emergency_rounded,
          title: 'Belum ada Kartu Darurat',
          message:
              'Isi golongan darah, alergi, dan kontak keluarga. Kartu bisa '
              'dibuka walau tanpa internet saat keadaan darurat.',
          action: FilledButton.icon(
            onPressed: _edit,
            icon: const Icon(Icons.add_rounded),
            label: const Text('Buat Kartu Darurat'),
          ),
        ),
        final card => RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            padding: pagePadding(context, hasAppBar: true),
            children: [
              if (_fromCache) const _OfflineBanner(),
              _CardView(card: card),
            ],
          ),
        ),
      },
    );
  }
}

class _OfflineBanner extends StatelessWidget {
  const _OfflineBanner();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: scheme.secondaryContainer,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(Icons.wifi_off_rounded, color: scheme.onSecondaryContainer),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Sedang offline. Menampilkan salinan yang tersimpan di HP.',
                style: TextStyle(color: scheme.onSecondaryContainer),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CardView extends StatelessWidget {
  const _CardView({required this.card});

  final EmergencyCard card;

  Future<void> _call(BuildContext context, EmergencyContact contact) async {
    final uri = Uri(scheme: 'tel', path: contact.phone.replaceAll(' ', ''));
    final ok = await launchUrl(uri);
    if (!ok && context.mounted) {
      showMessage(context, 'Tidak bisa membuka aplikasi telepon.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          color: scheme.errorContainer,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                Icon(
                  Icons.bloodtype_rounded,
                  size: 48,
                  color: scheme.onErrorContainer,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Golongan darah',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.onErrorContainer,
                        ),
                      ),
                      Text(
                        card.bloodType ?? 'Belum diisi',
                        style: theme.textTheme.displaySmall?.copyWith(
                          color: scheme.onErrorContainer,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        _InfoCard(
          icon: Icons.warning_amber_rounded,
          title: 'Alergi',
          text: card.allergies,
        ),
        _InfoCard(
          icon: Icons.favorite_rounded,
          title: 'Kondisi penting',
          text: card.conditions,
        ),
        _InfoCard(
          icon: Icons.medication_rounded,
          title: 'Obat rutin',
          text: card.routineMeds,
        ),
        const SizedBox(height: 4),
        SectionCard(
          title: 'Kontak darurat',
          icon: Icons.contact_phone_rounded,
          child: Column(
            children: [
              for (final c in card.contacts)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  minTileHeight: 56,
                  title: Text(c.name, style: theme.textTheme.titleMedium),
                  subtitle: Text(
                    [if (c.relation != null) c.relation!, c.phone].join(' · '),
                  ),
                  trailing: FilledButton.icon(
                    onPressed: () => _call(context, c),
                    icon: const Icon(Icons.call_rounded),
                    label: const Text('Telepon'),
                  ),
                ),
            ],
          ),
        ),
        if (card.updatedAt != null) ...[
          const SizedBox(height: 12),
          Text(
            'Diperbarui ${DateFormat('d MMM y, HH.mm', 'id').format(card.updatedAt!)}',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.icon, required this.title, this.text});

  final IconData icon;
  final String title;
  final String? text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: SectionCard(
      title: title,
      icon: icon,
      child: Text(
        text ?? 'Tidak ada',
        style: Theme.of(context).textTheme.bodyLarge,
      ),
    ),
  );
}
