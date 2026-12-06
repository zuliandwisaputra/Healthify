import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../models/emergency_card.dart';
import '../../repositories/emergency_repo.dart';
import '../../widgets/state_views.dart';
import '../../widgets/surface.dart';

/// Form buat/ubah Kartu Darurat (CRUD Create/Update, PRD FR-8.1).
class EmergencyCardFormScreen extends StatefulWidget {
  const EmergencyCardFormScreen({super.key, this.initial});

  final EmergencyCard? initial;

  @override
  State<EmergencyCardFormScreen> createState() =>
      _EmergencyCardFormScreenState();
}

class _ContactFields {
  _ContactFields([EmergencyContact? c])
    : name = TextEditingController(text: c?.name),
      phone = TextEditingController(text: c?.phone),
      relation = TextEditingController(text: c?.relation);

  final TextEditingController name;
  final TextEditingController phone;
  final TextEditingController relation;

  void dispose() {
    name.dispose();
    phone.dispose();
    relation.dispose();
  }
}

class _EmergencyCardFormScreenState extends State<EmergencyCardFormScreen> {
  static final _phonePattern = RegExp(r'^\+?[0-9][0-9\s\-]{5,19}$');

  final _formKey = GlobalKey<FormState>();
  late String? _bloodType = widget.initial?.bloodType;
  late final _allergies = TextEditingController(
    text: widget.initial?.allergies,
  );
  late final _conditions = TextEditingController(
    text: widget.initial?.conditions,
  );
  late final _routineMeds = TextEditingController(
    text: widget.initial?.routineMeds,
  );
  late final List<_ContactFields> _contacts = [
    for (final c in widget.initial?.contacts ?? const <EmergencyContact>[])
      _ContactFields(c),
    if (widget.initial?.contacts.isEmpty ?? true) _ContactFields(),
  ];
  bool _saving = false;

  @override
  void dispose() {
    _allergies.dispose();
    _conditions.dispose();
    _routineMeds.dispose();
    for (final c in _contacts) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final card = EmergencyCard(
      bloodType: _bloodType,
      allergies: _allergies.text,
      conditions: _conditions.text,
      routineMeds: _routineMeds.text,
      contacts: [
        for (final c in _contacts)
          EmergencyContact(
            name: c.name.text.trim(),
            phone: c.phone.text.trim(),
            relation: c.relation.text,
          ),
      ],
    );
    try {
      await context.read<EmergencyRepository>().save(card);
      if (!mounted) return;
      showMessage(context, 'Kartu Darurat disimpan.');
      context.pop(true);
    } on ApiException catch (e) {
      if (mounted) showMessage(context, e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.initial == null ? 'Buat Kartu Darurat' : 'Ubah Kartu Darurat',
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: pagePadding(context, hasAppBar: true),
          children: [
            Text('Golongan darah', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final type in EmergencyCard.bloodTypes)
                  ChoiceChip(
                    label: Text(type),
                    selected: _bloodType == type,
                    onSelected: (on) =>
                        setState(() => _bloodType = on ? type : null),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            TextFormField(
              controller: _allergies,
              maxLength: 1000,
              maxLines: 3,
              minLines: 1,
              decoration: const InputDecoration(
                labelText: 'Alergi',
                hintText: 'Mis. penisilin, udang',
              ),
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _conditions,
              maxLength: 1000,
              maxLines: 3,
              minLines: 1,
              decoration: const InputDecoration(
                labelText: 'Kondisi penting',
                hintText: 'Mis. hipertensi, asma',
              ),
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _routineMeds,
              maxLength: 1000,
              maxLines: 3,
              minLines: 1,
              decoration: const InputDecoration(
                labelText: 'Obat rutin',
                hintText: 'Mis. Amlodipine 5 mg pagi',
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Kontak darurat (1–3 orang)',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            for (var i = 0; i < _contacts.length; i++)
              _ContactCard(
                index: i,
                fields: _contacts[i],
                phonePattern: _phonePattern,
                onRemove: _contacts.length == 1
                    ? null
                    : () => setState(() => _contacts.removeAt(i).dispose()),
              ),
            if (_contacts.length < 3)
              OutlinedButton.icon(
                onPressed: () =>
                    setState(() => _contacts.add(_ContactFields())),
                icon: const Icon(Icons.person_add_alt_1_rounded),
                label: const Text('Tambah kontak'),
              ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: _saving
                  ? const SizedBox.square(
                      dimension: 24,
                      child: CircularProgressIndicator(strokeWidth: 2.5),
                    )
                  : const Text('Simpan kartu'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ContactCard extends StatelessWidget {
  const _ContactCard({
    required this.index,
    required this.fields,
    required this.phonePattern,
    this.onRemove,
  });

  final int index;
  final _ContactFields fields;
  final RegExp phonePattern;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 16),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Kontak ${index + 1}',
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                  ),
                  if (onRemove != null)
                    IconButton(
                      tooltip: 'Hapus kontak ${index + 1}',
                      onPressed: onRemove,
                      icon: const Icon(Icons.close_rounded),
                    ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Column(
                  children: [
                    TextFormField(
                      controller: fields.name,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(labelText: 'Nama'),
                      validator: (v) => (v?.trim().isEmpty ?? true)
                          ? 'Nama wajib diisi.'
                          : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: fields.phone,
                      keyboardType: TextInputType.phone,
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(
                          RegExp(r'[0-9+\-\s]'),
                        ),
                      ],
                      decoration: const InputDecoration(
                        labelText: 'Nomor telepon',
                        hintText: '08xx atau +62xx',
                      ),
                      validator: (v) => phonePattern.hasMatch(v?.trim() ?? '')
                          ? null
                          : 'Nomor telepon tidak valid.',
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: fields.relation,
                      decoration: const InputDecoration(
                        labelText: 'Hubungan (opsional)',
                        hintText: 'Mis. anak, suami',
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
