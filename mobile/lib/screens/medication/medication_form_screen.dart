import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/date_utils.dart';
import '../../models/medication.dart';
import '../../providers/medication_provider.dart';
import '../../widgets/state_views.dart';
import '../../widgets/surface.dart';
import 'medication_screen.dart' show dayNames;

/// S11 Form Obat: tambah atau ubah obat (nama, dosis, jam minum, hari aktif).
class MedicationFormScreen extends StatefulWidget {
  const MedicationFormScreen({super.key, this.medicationId});

  /// `null` = tambah obat baru.
  final int? medicationId;

  @override
  State<MedicationFormScreen> createState() => _MedicationFormScreenState();
}

class _MedicationFormScreenState extends State<MedicationFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final Medication? _existing = widget.medicationId == null
      ? null
      : context.read<MedicationProvider>().medicationById(widget.medicationId!);

  late final _name = TextEditingController(text: _existing?.name);
  late final _dosage = TextEditingController(text: _existing?.dosage);
  late final _notes = TextEditingController(text: _existing?.notes);
  late final List<String> _times = [...?_existing?.times];
  late final Set<int> _days = {
    ...(_existing?.daysOfWeek ?? const [1, 2, 3, 4, 5, 6, 7]),
  };
  late DateTime _startDate = _existing?.startDate ?? dateOnly(DateTime.now());
  late DateTime? _endDate = _existing?.endDate;
  late bool _active = _existing?.isActive ?? true;
  String? _timesError;
  String? _daysError;

  bool get _isEdit => widget.medicationId != null;

  @override
  void dispose() {
    _name.dispose();
    _dosage.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _addTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 7, minute: 0),
      helpText: 'Jam minum obat',
    );
    if (picked == null) return;
    final value = hhmm(picked);
    setState(() {
      if (_times.contains(value)) {
        _timesError = 'Jam $value sudah ada.';
        return;
      }
      _times
        ..add(value)
        ..sort();
      _timesError = null;
    });
  }

  Future<void> _pickDate({required bool start}) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: start ? _startDate : (_endDate ?? _startDate),
      firstDate: start ? DateTime(now.year - 5) : _startDate,
      lastDate: DateTime(now.year + 5),
      helpText: start ? 'Tanggal mulai' : 'Tanggal selesai',
    );
    if (picked == null) return;
    setState(() {
      if (start) {
        _startDate = picked;
        if (_endDate != null && _endDate!.isBefore(picked)) _endDate = null;
      } else {
        _endDate = picked;
      }
    });
  }

  Future<void> _save() async {
    // Validasi saat tombol ditekan (tombol tidak dinonaktifkan sebelumnya).
    final formOk = _formKey.currentState!.validate();
    setState(() {
      _timesError = _times.isEmpty ? 'Tambahkan minimal satu jam minum.' : null;
      _daysError = _days.isEmpty ? 'Pilih minimal satu hari.' : null;
    });
    if (!formOk || _timesError != null || _daysError != null) return;

    final input = MedicationInput(
      name: _name.text.trim(),
      dosage: _dosage.text,
      notes: _notes.text,
      startDate: _startDate,
      endDate: _endDate,
      daysOfWeek: _days.toList(),
      times: _times,
      isActive: _active,
    );
    final meds = context.read<MedicationProvider>();
    final ok = _isEdit
        ? await meds.updateMedication(widget.medicationId!, input)
        : await meds.createMedication(input);
    if (!mounted) return;
    if (ok) {
      showMessage(context, _isEdit ? 'Obat diperbarui.' : 'Obat ditambahkan.');
      context.pop();
    } else {
      showMessage(context, meds.errorMessage ?? 'Gagal menyimpan.');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isEdit && _existing == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Ubah obat')),
        body: const EmptyView(
          icon: Icons.search_off_rounded,
          title: 'Obat tidak ditemukan',
          message: 'Obat ini mungkin sudah dihapus.',
        ),
      );
    }

    final theme = Theme.of(context);
    final busy = context.watch<MedicationProvider>().isBusy;
    final localizations = MaterialLocalizations.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(_isEdit ? 'Ubah obat' : 'Tambah obat')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: pagePadding(context, hasAppBar: true),
          children: [
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              maxLength: 100,
              decoration: const InputDecoration(
                labelText: 'Nama obat',
                hintText: 'Mis. Amlodipine',
              ),
              validator: (v) =>
                  (v?.trim().isEmpty ?? true) ? 'Nama obat wajib diisi.' : null,
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _dosage,
              textInputAction: TextInputAction.next,
              maxLength: 100,
              decoration: const InputDecoration(
                labelText: 'Dosis (opsional)',
                hintText: 'Mis. 5 mg, 1 tablet',
              ),
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _notes,
              maxLength: 500,
              maxLines: 2,
              minLines: 1,
              decoration: const InputDecoration(
                labelText: 'Catatan (opsional)',
                hintText: 'Mis. sesudah makan',
              ),
            ),
            const SizedBox(height: 16),
            Text('Jam minum', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final t in _times)
                  InputChip(
                    label: Text(t, style: theme.textTheme.titleMedium),
                    onDeleted: () => setState(() => _times.remove(t)),
                    deleteButtonTooltipMessage: 'Hapus jam $t',
                  ),
                ActionChip(
                  avatar: const Icon(Icons.add_rounded),
                  label: const Text('Tambah jam'),
                  onPressed: _addTime,
                ),
              ],
            ),
            if (_timesError != null) _ErrorText(_timesError!),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: Text('Hari minum', style: theme.textTheme.titleMedium),
                ),
                TextButton(
                  onPressed: () => setState(() {
                    _days.length == 7
                        ? _days.clear()
                        : _days.addAll([1, 2, 3, 4, 5, 6, 7]);
                    _daysError = null;
                  }),
                  child: Text(_days.length == 7 ? 'Kosongkan' : 'Setiap hari'),
                ),
              ],
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var d = 1; d <= 7; d++)
                  FilterChip(
                    label: Text(dayNames[d - 1]),
                    selected: _days.contains(d),
                    onSelected: (on) => setState(() {
                      on ? _days.add(d) : _days.remove(d);
                      _daysError = null;
                    }),
                  ),
              ],
            ),
            if (_daysError != null) _ErrorText(_daysError!),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: _DateField(
                    label: 'Mulai',
                    value: localizations.formatMediumDate(_startDate),
                    onTap: () => _pickDate(start: true),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _DateField(
                    label: 'Selesai (opsional)',
                    value: _endDate == null
                        ? 'Tanpa batas'
                        : localizations.formatMediumDate(_endDate!),
                    onTap: () => _pickDate(start: false),
                    onClear: _endDate == null
                        ? null
                        : () => setState(() => _endDate = null),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Obat aktif'),
              subtitle: const Text(
                'Matikan untuk menghentikan pengingat sementara.',
              ),
              value: _active,
              onChanged: (v) => setState(() => _active = v),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: busy ? null : _save,
              child: busy
                  ? const SizedBox.square(
                      dimension: 24,
                      child: CircularProgressIndicator(strokeWidth: 2.5),
                    )
                  : Text(_isEdit ? 'Simpan perubahan' : 'Simpan obat'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorText extends StatelessWidget {
  const _ErrorText(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8, left: 4),
    child: Text(
      text,
      style: TextStyle(
        color: Theme.of(context).colorScheme.error,
        fontSize: 13,
      ),
    ),
  );
}

class _DateField extends StatelessWidget {
  const _DateField({
    required this.label,
    required this.value,
    required this.onTap,
    this.onClear,
  });

  final String label;
  final String value;
  final VoidCallback onTap;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(12),
    child: InputDecorator(
      decoration: InputDecoration(
        labelText: label,
        suffixIcon: onClear == null
            ? const Icon(Icons.calendar_month_rounded)
            : IconButton(
                tooltip: 'Hapus tanggal selesai',
                onPressed: onClear,
                icon: const Icon(Icons.close_rounded),
              ),
      ),
      child: Text(value),
    ),
  );
}
