import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../app/theme.dart';
import '../../providers/circle_provider.dart';
import '../../widgets/circle_visuals.dart';
import '../../widgets/state_views.dart';
import '../../widgets/surface.dart';

/// Form buat circle baru, atau ubah nama/ikon (pemilik) bila [circleId] diisi.
class CircleFormScreen extends StatefulWidget {
  const CircleFormScreen({super.key, this.circleId});

  final int? circleId;

  @override
  State<CircleFormScreen> createState() => _CircleFormScreenState();
}

class _CircleFormScreenState extends State<CircleFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  String _icon = 'family';

  bool get _isEdit => widget.circleId != null;

  @override
  void initState() {
    super.initState();
    if (_isEdit) {
      final detail = context
          .read<CircleProvider>()
          .detail(widget.circleId!)
          .value;
      if (detail != null) {
        _name.text = detail.name;
        _icon = detail.icon;
      }
    }
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final circles = context.read<CircleProvider>();
    // CRUD Create / Update lewat CircleProvider → CircleRepository.
    final ok = _isEdit
        ? await circles.updateCircle(
            widget.circleId!,
            name: _name.text,
            icon: _icon,
          )
        : await circles.createCircle(name: _name.text, icon: _icon) != null;
    if (!mounted) return;
    if (!ok) {
      showMessage(context, circles.errorMessage ?? 'Gagal menyimpan.');
      return;
    }
    showMessage(
      context,
      _isEdit
          ? 'Circle diperbarui.'
          : 'Circle dibuat. Bagikan kode undangannya ke keluarga.',
    );
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final busy = context.select<CircleProvider, bool>((c) => c.isBusy);

    return Scaffold(
      appBar: AppBar(title: Text(_isEdit ? 'Ubah circle' : 'Buat circle')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: pagePadding(context, hasAppBar: true),
          children: [
            TextFormField(
              controller: _name,
              autofocus: !_isEdit,
              maxLength: 40,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.done,
              decoration: const InputDecoration(
                labelText: 'Nama circle',
                hintText: 'mis. Keluarga Wulandari',
              ),
              validator: (value) {
                final text = value?.trim() ?? '';
                if (text.length < 2) return 'Nama minimal 2 karakter.';
                return null;
              },
              onFieldSubmitted: (_) => _save(),
            ),
            const SizedBox(height: 12),
            Text('Ikon', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            _IconGrid(
              selected: _icon,
              onSelected: (key) => setState(() => _icon = key),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: busy ? null : _save,
              child: busy
                  ? const SizedBox.square(
                      dimension: 24,
                      child: CircularProgressIndicator(strokeWidth: 2.5),
                    )
                  : Text(_isEdit ? 'Simpan perubahan' : 'Buat circle'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Pilihan ikon: kotak 4 kolom, yang terpilih diberi border & centang.
class _IconGrid extends StatelessWidget {
  const _IconGrid({required this.selected, required this.onSelected});

  final String selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    return GridView.count(
      crossAxisCount: 4,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      childAspectRatio: 0.9,
      children: [
        for (final MapEntry(key: key, value: (icon, label))
            in circleIcons.entries)
          Semantics(
            selected: key == selected,
            button: true,
            label: 'Ikon $label',
            excludeSemantics: true,
            onTap: () => onSelected(key),
            child: AppCard(
              padding: const EdgeInsets.all(6),
              radius: 18,
              color: key == selected ? p.selectedPill : null,
              borderColor: key == selected ? p.greenText : null,
              onTap: () => onSelected(key),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    key == selected ? Icons.check_circle_rounded : icon,
                    color: key == selected ? p.onSelectedPill : p.greenText,
                    size: 28,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: key == selected ? p.onSelectedPill : p.label,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
