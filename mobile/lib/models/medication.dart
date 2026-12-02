import '../core/date_utils.dart';

/// Obat milik user (respons `GET /api/medications`).
class Medication {
  const Medication({
    required this.id,
    required this.name,
    required this.startDate,
    required this.daysOfWeek,
    required this.times,
    this.dosage,
    this.notes,
    this.endDate,
    this.isActive = true,
  });

  factory Medication.fromJson(Map<String, dynamic> json) => Medication(
    id: json['id'] as int,
    name: json['name'] as String,
    dosage: json['dosage'] as String?,
    notes: json['notes'] as String?,
    startDate: parseApiDate(json['start_date'] as String),
    endDate: json['end_date'] == null
        ? null
        : parseApiDate(json['end_date'] as String),
    daysOfWeek: [for (final d in json['days_of_week'] as List) d as int],
    times: [for (final t in json['times'] as List) t as String],
    isActive: json['is_active'] as bool? ?? true,
  );

  final int id;
  final String name;
  final String? dosage;
  final String? notes;
  final DateTime startDate;
  final DateTime? endDate;

  /// Hari ISO: 1 = Senin ... 7 = Minggu.
  final List<int> daysOfWeek;

  /// Jam minum "HH:mm", terurut.
  final List<String> times;
  final bool isActive;

  bool get everyDay => daysOfWeek.length == 7;
}

/// Data form tambah/ubah obat (body `POST`/`PUT /api/medications`).
class MedicationInput {
  const MedicationInput({
    required this.name,
    required this.startDate,
    required this.daysOfWeek,
    required this.times,
    this.dosage,
    this.notes,
    this.endDate,
    this.isActive = true,
  });

  final String name;
  final String? dosage;
  final String? notes;
  final DateTime startDate;
  final DateTime? endDate;
  final List<int> daysOfWeek;
  final List<String> times;
  final bool isActive;

  Map<String, dynamic> toJson() => {
    'name': name,
    'dosage': (dosage?.trim().isEmpty ?? true) ? null : dosage!.trim(),
    'notes': (notes?.trim().isEmpty ?? true) ? null : notes!.trim(),
    'start_date': apiDate(startDate),
    'end_date': endDate == null ? null : apiDate(endDate!),
    'days_of_week': ([...daysOfWeek]..sort()),
    'times': ([...times]..sort()),
    'is_active': isActive,
  };
}

/// Status dosis (kolom `medication_logs.status`).
enum DoseStatus {
  pending('pending', 'Belum'),
  taken('taken', 'Diminum'),
  skipped('skipped', 'Dilewati'),
  missed('missed', 'Terlewat');

  const DoseStatus(this.apiValue, this.label);

  final String apiValue;
  final String label;

  static DoseStatus fromApi(String value) =>
      values.firstWhere((s) => s.apiValue == value, orElse: () => pending);
}

/// Satu dosis terjadwal hari ini (respons `GET /api/medication-logs/today`).
class MedicationDose {
  const MedicationDose({
    required this.id,
    required this.medicationId,
    required this.medicationName,
    required this.scheduledAt,
    required this.status,
    this.dosage,
    this.takenAt,
  });

  factory MedicationDose.fromJson(Map<String, dynamic> json) => MedicationDose(
    id: json['id'] as int,
    medicationId: json['medication_id'] as int,
    medicationName: json['medication_name'] as String,
    dosage: json['dosage'] as String?,
    scheduledAt: DateTime.parse(json['scheduled_at'] as String).toLocal(),
    status: DoseStatus.fromApi(json['status'] as String),
    takenAt: json['taken_at'] == null
        ? null
        : DateTime.parse(json['taken_at'] as String).toLocal(),
  );

  final int id;
  final int medicationId;
  final String medicationName;
  final String? dosage;
  final DateTime scheduledAt;
  final DoseStatus status;
  final DateTime? takenAt;

  MedicationDose copyWith({DoseStatus? status, DateTime? takenAt}) =>
      MedicationDose(
        id: id,
        medicationId: medicationId,
        medicationName: medicationName,
        dosage: dosage,
        scheduledAt: scheduledAt,
        status: status ?? this.status,
        takenAt: status == DoseStatus.taken ? (takenAt ?? this.takenAt) : null,
      );
}
