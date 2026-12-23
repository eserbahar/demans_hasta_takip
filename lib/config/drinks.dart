/// The usual vessel of a drink with its approximate content. Amounts are
/// entered in vessels and stored in ml, so that all drinks can be added up.
class Vessel {
  final String name;
  final String shortName;
  final int ml;

  const Vessel(this.name, this.shortName, this.ml);
}

const _waterGlass = Vessel('su bardağı', 'bardak', 200);

const drinks = {
  'Su': _waterGlass,
  'Çay': Vessel('çay bardağı', 'çay bardağı', 100),
  'Meyve Suyu': _waterGlass,
  'Ayran': _waterGlass,
  'Çorba': Vessel('kase', 'kase', 250),
  'Süt': _waterGlass,
  'Diğer': _waterGlass,
};

/// Offered numbers of vessels, with their labels.
final vesselCounts = {0.5: '½', 1.0: '1', 1.5: '1½', 2.0: '2', 3.0: '3'};

int vesselMl(String drink, double count) => (drinks[drink]!.ml * count).round();

/// "1½ bardak Su (300 ml)", or "150 ml Su" for an amount that was typed in ml
/// in an older version.
String describeDrink(String drink, int ml) {
  final vessel = drinks[drink];
  for (final MapEntry(key: count, value: label) in vesselCounts.entries) {
    if (vessel != null && vesselMl(drink, count) == ml) {
      return '$label ${vessel.shortName} $drink ($ml ml)';
    }
  }
  return '$ml ml $drink';
}
