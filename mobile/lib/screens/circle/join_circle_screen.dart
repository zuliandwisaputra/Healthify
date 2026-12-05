import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../app/theme.dart';
import '../../providers/circle_provider.dart';
import '../../widgets/state_views.dart';
import '../../widgets/surface.dart';

/// Gabung circle dengan kode undangan 6 karakter (PRD FR-4.1).
class JoinCircleScreen extends StatefulWidget {
  const JoinCircleScreen({super.key});

  @override
  State<JoinCircleScreen> createState() => _JoinCircleScreenState();
}

class _JoinCircleScreenState extends State<JoinCircleScreen> {
  final _code = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _join() async {
    final code = _code.text.trim();
    if (code.length != 6) {
      setState(() => _error = 'Kode undangan terdiri dari 6 karakter.');
      return;
    }
    setState(() => _error = null);
    final circles = context.read<CircleProvider>();
    // CRUD Create: tambah diri sendiri ke circle_members lewat kode.
    final id = await circles.joinCircle(code);
    if (!mounted) return;
    if (id == null) {
      setState(() => _error = circles.errorMessage ?? 'Gagal bergabung.');
      return;
    }
    final name = circles.detail(id).value?.name ?? 'circle';
    showMessage(context, 'Berhasil bergabung ke $name.');
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    final busy = context.select<CircleProvider, bool>((c) => c.isBusy);

    return Scaffold(
      appBar: AppBar(title: const Text('Gabung circle')),
      body: ListView(
        padding: pagePadding(context, hasAppBar: true),
        children: [
          Row(
            children: [
              TintIcon(icon: Icons.vpn_key_rounded, color: p.green),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Minta kode undangan ke pemilik atau anggota circle. '
                  'Kodenya ada di halaman detail circle mereka.',
                  style: theme.textTheme.bodyMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          TextField(
            controller: _code,
            autofocus: true,
            textAlign: TextAlign.center,
            textCapitalization: TextCapitalization.characters,
            textInputAction: TextInputAction.go,
            autocorrect: false,
            enableSuggestions: false,
            style: theme.textTheme.headlineMedium?.copyWith(
              letterSpacing: 8,
              fontWeight: FontWeight.w800,
            ),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp('[a-zA-Z0-9]')),
              LengthLimitingTextInputFormatter(6),
              _UpperCaseFormatter(),
            ],
            decoration: InputDecoration(
              labelText: 'Kode undangan',
              hintText: 'K7Q2MX',
              errorText: _error,
              errorMaxLines: 3,
            ),
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
            onSubmitted: (_) => _join(),
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: busy ? null : _join,
            child: busy
                ? const SizedBox.square(
                    dimension: 24,
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  )
                : const Text('Gabung'),
          ),
        ],
      ),
    );
  }
}

class _UpperCaseFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) => newValue.copyWith(text: newValue.text.toUpperCase());
}
