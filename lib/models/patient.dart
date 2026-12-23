const bloodTypes = ['0+', '0-', 'A+', 'A-', 'B+', 'B-', 'AB+', 'AB-'];

/// "A+" as it is written in Turkey: "A Rh+".
String bloodTypeLabel(String bloodType) =>
    '${bloodType.substring(0, bloodType.length - 1)} Rh${bloodType.substring(bloodType.length - 1)}';

/// Supabase-backed patient row from the `patients` table.
class RemotePatient {
  /// The columns [RemotePatient.fromMap] reads.
  static const columns = 'id, full_name, birth_date, blood_type, medical_conditions, '
      'emergency_contact, caregiver_name, notes';

  final String id;
  final String fullName;
  final DateTime? birthDate;
  final String? bloodType;
  final List<String> medicalConditions;
  final String? emergencyContact;
  final String? caregiverName;
  final String? notes;

  const RemotePatient({
    required this.id,
    required this.fullName,
    required this.birthDate,
    required this.medicalConditions,
    this.bloodType,
    this.emergencyContact,
    this.caregiverName,
    this.notes,
  });

  factory RemotePatient.fromMap(Map<String, dynamic> map) {
    return RemotePatient(
      id: map['id'] as String,
      fullName: map['full_name'] as String,
      birthDate: map['birth_date'] == null
          ? null
          : DateTime.tryParse(map['birth_date'] as String),
      bloodType: map['blood_type'] as String?,
      medicalConditions: (map['medical_conditions'] as List<dynamic>? ?? [])
          .map((condition) => condition.toString())
          .toList(),
      emergencyContact: map['emergency_contact'] as String?,
      caregiverName: map['caregiver_name'] as String?,
      notes: map['notes'] as String?,
    );
  }

  /// Splits [emergencyContact], one free text column, into name and phone.
  /// Text without a recognisable phone number at the end is all name.
  ({String name, String phone}) get emergencyContactParts {
    final text = (emergencyContact ?? '').trim();
    final match = RegExp(r'[+(]?\d[\d\s()/.-]{5,}$').firstMatch(text);
    if (match == null) return (name: text, phone: '');
    return (
      name: text.substring(0, match.start).replaceFirst(RegExp(r'[\s,:;-]+$'), ''),
      phone: match.group(0)!.trim(),
    );
  }
}
