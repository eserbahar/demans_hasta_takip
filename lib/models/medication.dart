const mealTimingLabels = {'ac': 'Aç karnına', 'tok': 'Tok karnına'};

/// One planned daily dose. A medicine taken twice a day is two of these.
class Medication {
  final String id;
  final String name;
  final String dosage;

  /// Local time as HH:mm.
  final String plannedTime;

  /// A key of [mealTimingLabels], or null when not specified.
  final String? mealTiming;
  bool isTaken;
  String? takenTime;

  /// Name and dose as recorded when today's dose was given, which can differ
  /// from the current ones after an edit.
  String? takenAs;

  Medication({
    required this.id,
    required this.name,
    required this.dosage,
    required this.plannedTime,
    this.mealTiming,
    this.isTaken = false,
    this.takenTime,
    this.takenAs,
  });

  factory Medication.fromMap(Map<String, dynamic> map) {
    return Medication(
      id: map['id'] as String,
      name: map['name'] as String,
      dosage: map['dosage'] as String,
      plannedTime: (map['scheduled_time'] as String).substring(0, 5),
      mealTiming: map['meal_timing'] as String?,
    );
  }

  String get label => '$name $dosage';

  String? get mealTimingLabel => mealTimingLabels[mealTiming];

  /// Equal for doses of the same medicine and strength.
  String get groupKey => keyFor(name, dosage);

  static String keyFor(String name, String dosage) =>
      '${name.trim().toLowerCase()}|${dosage.toLowerCase().replaceAll(' ', '')}';
}

/// Value for the legacy `medications.time_slot` column, derived from HH:mm.
String timeSlotFor(String time) {
  final hour = int.parse(time.split(':').first);
  if (hour >= 5 && hour < 11) return 'Sabah';
  if (hour >= 11 && hour < 17) return 'Öğle';
  if (hour >= 17 && hour < 21) return 'Akşam';
  return 'Gece';
}
