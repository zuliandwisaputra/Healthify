/// Jenis kelamin sesuai nilai kolom `users.gender` di server.
enum Gender {
  male('male', 'Laki-laki'),
  female('female', 'Perempuan');

  const Gender(this.apiValue, this.label);

  final String apiValue;
  final String label;

  static Gender? fromApi(String? value) {
    for (final gender in values) {
      if (gender.apiValue == value) return gender;
    }
    return null;
  }
}

/// User yang sedang login (respons `GET /api/me`).
class AppUser {
  const AppUser({
    required this.id,
    required this.name,
    required this.email,
    this.avatarUrl,
    this.birthDate,
    this.gender,
    this.heightCm,
    this.profileCompleted = false,
    this.initialWeightKg,
  });

  factory AppUser.fromJson(Map<String, dynamic> json) => AppUser(
    id: json['id'] as int,
    name: json['name'] as String,
    email: json['email'] as String,
    avatarUrl: json['avatar_url'] as String?,
    birthDate: json['birth_date'] == null
        ? null
        : DateTime.parse(json['birth_date'] as String),
    gender: Gender.fromApi(json['gender'] as String?),
    heightCm: json['height_cm'] as int?,
    profileCompleted: json['profile_completed'] as bool? ?? false,
    initialWeightKg: (json['initial_weight_kg'] as num?)?.toDouble(),
  );

  final int id;
  final String name;
  final String email;
  final String? avatarUrl;
  final DateTime? birthDate;
  final Gender? gender;
  final int? heightCm;
  final bool profileCompleted;

  /// Berat badan dari onboarding. Hanya disimpan lokal sampai tabel
  /// `daily_logs` tersedia (Fase 2), lalu dikirim ke server.
  final double? initialWeightKg;

  /// Nama depan untuk sapaan di Beranda.
  String get firstName => name.trim().split(RegExp(r'\s+')).first;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'email': email,
    'avatar_url': avatarUrl,
    'birth_date': birthDate == null ? null : _dateOnly(birthDate!),
    'gender': gender?.apiValue,
    'height_cm': heightCm,
    'profile_completed': profileCompleted,
    'initial_weight_kg': initialWeightKg,
  };

  AppUser copyWith({double? initialWeightKg}) => AppUser(
    id: id,
    name: name,
    email: email,
    avatarUrl: avatarUrl,
    birthDate: birthDate,
    gender: gender,
    heightCm: heightCm,
    profileCompleted: profileCompleted,
    initialWeightKg: initialWeightKg ?? this.initialWeightKg,
  );

  static String _dateOnly(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}

/// Format tanggal `YYYY-MM-DD` untuk dikirim ke API.
String formatApiDate(DateTime date) => AppUser._dateOnly(date);
