import 'package:flutter/material.dart';

import '../../core/api_client.dart';
import '../../models/server_status.dart';
import '../../repositories/system_repo.dart';

/// Layar sementara Fase 0: membuktikan aplikasi bisa memanggil
/// `GET /api/ping` di Laravel. Diganti Splash/Login mulai Fase 1.
///
/// Catatan lapisan: layar ini memanggil repository, bukan HTTP langsung.
/// Mulai Fase 1 semua layar memakai provider (ChangeNotifier).
class SetupCheckScreen extends StatefulWidget {
  const SetupCheckScreen({super.key, required this.repository});

  final SystemRepository repository;

  @override
  State<SetupCheckScreen> createState() => _SetupCheckScreenState();
}

enum _CheckPhase { loading, connected, failed }

class _SetupCheckScreenState extends State<SetupCheckScreen> {
  _CheckPhase _phase = _CheckPhase.loading;
  ServerStatus? _status;
  String? _error;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    setState(() {
      _phase = _CheckPhase.loading;
      _error = null;
    });
    try {
      final status = await widget.repository.ping();
      if (!mounted) return;
      setState(() {
        _status = status;
        _phase = _CheckPhase.connected;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _phase = _CheckPhase.failed;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    // Skill flutter-animations: hormati pengaturan "kurangi animasi".
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const _BrandHeader(),
                  const SizedBox(height: 32),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Semantics(
                        liveRegion: true,
                        child: AnimatedSwitcher(
                          duration: reduceMotion
                              ? Duration.zero
                              : const Duration(milliseconds: 300),
                          reverseDuration: reduceMotion
                              ? Duration.zero
                              : const Duration(milliseconds: 150),
                          switchInCurve: Curves.easeOutCubic,
                          switchOutCurve: Curves.easeInCubic,
                          child: _buildStatus(context),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    onPressed: _phase == _CheckPhase.loading ? null : _check,
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Cek ulang'),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'API: ${widget.repository.baseUrl}',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStatus(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return switch (_phase) {
      _CheckPhase.loading => const _StatusView(
        key: ValueKey(_CheckPhase.loading),
        leading: SizedBox.square(
          dimension: 40,
          child: CircularProgressIndicator(strokeWidth: 4),
        ),
        title: 'Menghubungi server…',
        lines: ['Mohon tunggu sebentar.'],
      ),
      _CheckPhase.connected => _StatusView(
        key: const ValueKey(_CheckPhase.connected),
        leading: Icon(
          Icons.check_circle_rounded,
          size: 48,
          color: scheme.tertiary,
        ),
        title: 'Terhubung ke server',
        lines: [
          'Aplikasi: ${_status!.app}',
          'Laravel: ${_status!.laravelVersion}',
          'Waktu server: ${_formatTime(_status!.serverTime)}',
        ],
      ),
      _CheckPhase.failed => _StatusView(
        key: const ValueKey(_CheckPhase.failed),
        leading: Icon(Icons.cloud_off_rounded, size: 48, color: scheme.error),
        title: 'Belum terhubung',
        lines: [
          _error ?? 'Terjadi kesalahan.',
          'Jalankan: php artisan serve --host=0.0.0.0 --port=8000',
        ],
      ),
    };
  }

  static String _formatTime(DateTime time) {
    final local = time.toLocal();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(local.hour)}:${two(local.minute)}:${two(local.second)}';
  }
}

class _BrandHeader extends StatelessWidget {
  const _BrandHeader();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Column(
      children: [
        ExcludeSemantics(
          child: Container(
            width: 88,
            height: 88,
            decoration: BoxDecoration(
              color: scheme.primaryContainer,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.favorite_rounded,
              size: 44,
              color: scheme.primary,
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'Healthify',
          style: theme.textTheme.headlineMedium?.copyWith(
            color: scheme.onSurface,
          ),
          semanticsLabel: 'Healthify',
        ),
        const SizedBox(height: 4),
        Text(
          'Cek koneksi ke server',
          style: theme.textTheme.bodyLarge?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _StatusView extends StatelessWidget {
  const _StatusView({
    super.key,
    required this.leading,
    required this.title,
    required this.lines,
  });

  final Widget leading;
  final String title;
  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        leading,
        const SizedBox(height: 16),
        Text(
          title,
          textAlign: TextAlign.center,
          style: theme.textTheme.titleLarge,
        ),
        const SizedBox(height: 8),
        for (final line in lines)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              line,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
      ],
    );
  }
}
