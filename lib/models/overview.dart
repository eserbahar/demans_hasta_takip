import '../config/activity_categories.dart';
import 'entries.dart';
import 'medication_logs.dart';

typedef Rows = List<Map<String, dynamic>>;

/// Everything logged for one category on one day.
class DaySummary {
  int entries = 0;
  double _sum = 0;
  int _measured = 0;

  /// Sum of the logged amounts, or null when nothing measurable was logged.
  double? get total => _measured == 0 ? null : _sum;
  double? get average => _measured == 0 ? null : _sum / _measured;

  void add(num? amount) {
    entries++;
    if (amount == null) return;
    _sum += amount;
    _measured++;
  }
}

class CategoryTrend {
  final List<DaySummary> days;
  int _ratingSum = 0;
  int _ratings = 0;

  CategoryTrend(int length) : days = List.generate(length, (_) => DaySummary());

  int get daysWithEntries => days.where((day) => day.entries > 0).length;
  bool get isEmpty => daysWithEntries == 0;
  double? get averageRating => _ratings == 0 ? null : _ratingSum / _ratings;

  /// Mean of the daily totals. Days without entries do not count as zero, and
  /// today is left out because it is not finished, unless it is all there is.
  double? get dailyAverage {
    final totals = [for (final day in days) ?day.total];
    if (totals.isEmpty) return null;
    final counted =
        days.last.total != null && totals.length > 1 ? totals.sublist(0, totals.length - 1) : totals;
    return counted.reduce((a, b) => a + b) / counted.length;
  }

  void _add(int day, num? amount, int? rating) {
    days[day].add(amount);
    if (rating != null) {
      _ratingSum += rating;
      _ratings++;
    }
  }
}

/// One measurement; [second] is only used for the diastolic pressure.
class VitalPoint {
  final DateTime time;
  final double value;
  final double? second;

  const VitalPoint(this.time, this.value, [this.second]);
}

/// The last [length] days up to and including today.
class Overview {
  final DateTime start;
  final int length;
  final Map<ActivityCategoryId, CategoryTrend> trends;
  final List<VitalPoint> bloodPressure = [];
  final List<VitalPoint> pulse = [];
  final List<VitalPoint> temperature = [];

  Overview._(this.start, this.length)
      : trends = {for (final id in ActivityCategoryId.values) id: CategoryTrend(length)};

  DateTime dayAt(int index) => DateTime(start.year, start.month, start.day + index);

  static DateTime startFor(DateTime today, int length) =>
      DateTime(today.year, today.month, today.day - length + 1);

  int? _indexOf(DateTime time) {
    // UTC dates, so that a clock change does not make a day shorter.
    final index = DateTime.utc(time.year, time.month, time.day)
        .difference(DateTime.utc(start.year, start.month, start.day))
        .inDays;
    return index >= 0 && index < length ? index : null;
  }

  /// [tables] maps a table name to its rows, oldest first.
  factory Overview.fromRows(DateTime today, int length, Map<String, Rows> tables) {
    final overview = Overview._(startFor(today, length), length);

    void addAll(
      ActivityCategoryId id,
      Iterable<Map<String, dynamic>> rows,
      num? Function(Map<String, dynamic> row) amount,
    ) {
      for (final row in rows) {
        final index = overview._indexOf(_timeOf(row));
        if (index != null) overview.trends[id]!._add(index, amount(row), row['rating'] as int?);
      }
    }

    // A cancellation only concerns its own day, as in the daily view.
    final dosesPerDay = <int, Rows>{};
    for (final row in tables['medication_logs']!.reversed) {
      final index = overview._indexOf(_timeOf(row));
      if (index != null) dosesPerDay.putIfAbsent(index, () => []).add(row);
    }
    for (final rows in dosesPerDay.values) {
      addAll(ActivityCategoryId.medication, activeDoseLogs(rows), (_) => 1);
    }
    addAll(ActivityCategoryId.fluid, tables['fluid_entries']!, (row) => row['amount_ml'] as num);
    addAll(ActivityCategoryId.urine, tables['urine_entries']!, (row) => row['amount_ml'] as num);
    addAll(ActivityCategoryId.bowel, tables['bowel_entries']!, (_) => 1);
    addAll(
      ActivityCategoryId.nutrition,
      tables['nutrition_entries']!,
      (row) => row['portion_percent'] as num?,
    );
    for (final descriptor in activityCategories) {
      final category = descriptor.activityDbCategory;
      if (category == null) continue;
      addAll(
        descriptor.id,
        tables['activity_entries']!.where((row) => row['category'] == category.dbValue),
        (row) => row['duration_minutes'] as num?,
      );
    }

    addAll(ActivityCategoryId.vitals, tables['vitals_entries']!, (_) => null);
    for (final row in tables['vitals_entries']!) {
      final time = _timeOf(row);
      if (overview._indexOf(time) == null) continue;
      double? number(String column) => (row[column] as num?)?.toDouble();
      final systolic = number('bp_systolic');
      final diastolic = number('bp_diastolic');
      if (systolic != null && diastolic != null) {
        overview.bloodPressure.add(VitalPoint(time, systolic, diastolic));
      }
      final pulse = number('pulse_bpm');
      if (pulse != null) overview.pulse.add(VitalPoint(time, pulse));
      final temperature = number('temperature_c');
      if (temperature != null) overview.temperature.add(VitalPoint(time, temperature));
    }
    return overview;
  }

  static DateTime _timeOf(Map<String, dynamic> row) =>
      DateTime.parse(row['logged_at'] as String).toLocal();
}

/// Turkish number format: 1.250 and 36,6.
String formatNumber(num value, {int decimals = 0}) {
  final parts = value.toStringAsFixed(decimals).split('.');
  final whole = parts.first.replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]}.');
  final fraction = parts.length > 1 ? parts[1].replaceAll(RegExp(r'0+$'), '') : '';
  return fraction.isEmpty ? whole : '$whole,$fraction';
}
