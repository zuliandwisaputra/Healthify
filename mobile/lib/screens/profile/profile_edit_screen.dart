import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../models/app_user.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/state_views.dart';
import '../../widgets/surface.dart';

/// Ubah profil (PRD FR-9.1): nama & data dasar → `PUT /api/me`.
class ProfileEditScreen extends StatefulWidget {
  const ProfileEditScreen({super.key});

  @override
  State<ProfileEditScreen> createState() => _ProfileEditScreenState();
}

class _ProfileEditScreenState extends State<ProfileEditScreen> {
  final _formKey = GlobalKey<FormState>();
  late final AppUser _user = context.read<AuthProvider>().user!;
  late final _name = TextEditingController(text: _user.name);
  late final _height = TextEditingController(
    text: _user.heightCm?.toString() ?? '',
  );
  late DateTime? _birthDate = _user.birthDate;
  late Gender? _gender = _user.gender;

  @override
  void dispose() {
    _name.dispose();
    _height.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final auth = context.read<AuthProvider>();
    final ok = await auth.updateProfile(
      name: _name.text.trim(),
      birthDate: _birthDate!,
      gender: _gender!,
      heightCm: int.parse(_height.text.trim()),
    );
    if (!mounted) return;
    showMessage(
      context,
      ok ? 'Profil diperbarui.' : auth.errorMessage ?? 'Gagal menyimpan.',
    );
    if (ok) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final busy = context.watch<AuthProvider>().isBusy;
    final localizations = MaterialLocalizations.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Ubah profil')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: pagePadding(context, hasAppBar: true),
          children: [
            TextFormField(
              controller: _name,
              maxLength: 100,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Nama'),
              validator: (v) =>
                  (v?.trim().isEmpty ?? true) ? 'Nama wajib diisi.' : null,
            ),
            const SizedBox(height: 8),
            FormField<DateTime>(
              initialValue: _birthDate,
              autovalidateMode: AutovalidateMode.onUserInteraction,
              validator: (v) => v == null ? 'Tanggal lahir wajib diisi.' : null,
              builder: (field) => InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () async {
                  final now = DateTime.now();
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _birthDate ?? DateTime(now.year - 25),
                    firstDate: DateTime(1900),
                    lastDate: now,
                    helpText: 'Pilih tanggal lahir',
                    initialEntryMode: DatePickerEntryMode.calendarOnly,
                  );
                  if (picked == null) return;
                  setState(() => _birthDate = picked);
                  field.didChange(picked);
                },
                child: InputDecorator(
                  decoration: InputDecoration(
                    labelText: 'Tanggal lahir',
                    errorText: field.errorText,
                    suffixIcon: const Icon(Icons.calendar_month_rounded),
                  ),
                  child: Text(
                    _birthDate == null
                        ? 'Pilih tanggal'
                        : localizations.formatFullDate(_birthDate!),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text('Jenis kelamin', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            FormField<Gender>(
              initialValue: _gender,
              autovalidateMode: AutovalidateMode.onUserInteraction,
              validator: (v) => v == null ? 'Pilih jenis kelamin.' : null,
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
                      selected: {?_gender},
                      emptySelectionAllowed: true,
                      showSelectedIcon: false,
                      style: const ButtonStyle(
                        minimumSize: WidgetStatePropertyAll(Size(0, 48)),
                      ),
                      onSelectionChanged: (s) {
                        if (s.isEmpty) return;
                        setState(() => _gender = s.first);
                        field.didChange(s.first);
                      },
                    ),
                  ),
                  if (field.errorText != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8, left: 12),
                      child: Text(
                        field.errorText!,
                        style: TextStyle(
                          color: theme.colorScheme.error,
                          fontSize: 13,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            TextFormField(
              controller: _height,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'Tinggi badan',
                suffixText: 'cm',
              ),
              validator: (v) {
                final cm = int.tryParse(v?.trim() ?? '');
                if (cm == null) return 'Tinggi badan wajib diisi.';
                if (cm < 50 || cm > 250) return 'Isi antara 50–250 cm.';
                return null;
              },
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: busy ? null : _save,
              child: busy
                  ? const SizedBox.square(
                      dimension: 24,
                      child: CircularProgressIndicator(strokeWidth: 2.5),
                    )
                  : const Text('Simpan profil'),
            ),
          ],
        ),
      ),
    );
  }
}
