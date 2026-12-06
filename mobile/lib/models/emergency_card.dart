/// Kontak darurat (maks. 3 per kartu).
class EmergencyContact {
  const EmergencyContact({
    required this.name,
    required this.phone,
    this.relation,
  });

  factory EmergencyContact.fromJson(Map<String, dynamic> json) =>
      EmergencyContact(
        name: json['name'] as String,
        phone: json['phone'] as String,
        relation: json['relation'] as String?,
      );

  final String name;
  final String phone;
  final String? relation;

  Map<String, dynamic> toJson() => {
    'name': name,
    'phone': phone,
    'relation': (relation?.trim().isEmpty ?? true) ? null : relation!.trim(),
  };
}

/// Kartu Darurat (PRD M8). Salinannya disimpan di SharedPreferences
/// (`emergency_card_cache`) agar bisa dibuka saat offline.
class EmergencyCard {
  const EmergencyCard({
    this.bloodType,
    this.allergies,
    this.conditions,
    this.routineMeds,
    this.contacts = const [],
    this.updatedAt,
  });

  factory EmergencyCard.fromJson(Map<String, dynamic> json) => EmergencyCard(
    bloodType: json['blood_type'] as String?,
    allergies: json['allergies'] as String?,
    conditions: json['conditions'] as String?,
    routineMeds: json['routine_meds'] as String?,
    contacts: [
      for (final c in (json['contacts'] as List<dynamic>? ?? []))
        EmergencyContact.fromJson(c as Map<String, dynamic>),
    ],
    updatedAt: json['updated_at'] == null
        ? null
        : DateTime.parse(json['updated_at'] as String).toLocal(),
  );

  static const bloodTypes = ['A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-'];

  final String? bloodType;
  final String? allergies;
  final String? conditions;
  final String? routineMeds;
  final List<EmergencyContact> contacts;
  final DateTime? updatedAt;

  /// Body `PUT /api/emergency-card` (tanpa updated_at).
  Map<String, dynamic> toRequestJson() => {
    'blood_type': bloodType,
    'allergies': _blankToNull(allergies),
    'conditions': _blankToNull(conditions),
    'routine_meds': _blankToNull(routineMeds),
    'contacts': [for (final c in contacts) c.toJson()],
  };

  /// JSON untuk cache SharedPreferences (format sama dengan respons API).
  Map<String, dynamic> toJson() => {
    ...toRequestJson(),
    'updated_at': updatedAt?.toUtc().toIso8601String(),
  };

  static String? _blankToNull(String? value) =>
      (value?.trim().isEmpty ?? true) ? null : value!.trim();
}
