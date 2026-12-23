import 'package:flutter/material.dart';

import '../config/activity_categories.dart';
import '../config/app_colors.dart';
import '../config/request_helpers.dart';
import '../main.dart' show supabase;
import '../models/overview.dart';
import '../widgets/medical_notice.dart';
import '../widgets/trend_chart.dart';

const _tables = {
  'medication_logs': 'medication_id, status, rating, logged_at',
  'vitals_entries': 'rating, temperature_c, pulse_bpm, bp_systolic, bp_diastolic, logged_at',
  'nutrition_entries': 'rating, portion_percent, logged_at',
  'fluid_entries': 'amount_ml, rating, logged_at',
  'urine_entries': 'amount_ml, rating, logged_at',
  'bowel_entries': 'rating, logged_at',
  'activity_entries': 'category, rating, duration_minutes, logged_at',
};

const _diastolicColor = Color(0xFF3E7CB1);

/// Trends of all categories over the last 7, 30 or 90 days.
class OverviewTab extends StatefulWidget {
  final String patientId;

  /// Shows a day in the daily view.
  final ValueChanged<DateTime> onOpenDay;

  const OverviewTab({super.key, required this.patientId, required this.onOpenDay});

  @override
  State<OverviewTab> createState() => _OverviewTabState();
}

class _OverviewTabState extends State<OverviewTab> {
  int _length = 7;
  Overview? _overview;
  bool _loadFailed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final length = _length;
    setState(() {
      _overview = null;
      _loadFailed = false;
    });
    Overview? overview;
    try {
      final today = DateTime.now();
      final rows = await Future.wait([
        for (final MapEntry(key: table, value: columns) in _tables.entries)
          _fetchAll(table, columns, today, length),
      ]).timeout(requestTimeout);
      overview = Overview.fromRows(
        today,
        length,
        Map.fromIterables(_tables.keys, rows),
      );
    } catch (error) {
      debugPrint('Genel bakış yüklenemedi: $error');
    }
    // Ignore a late answer for a period the user has already left.
    if (!mounted || length != _length) return;
    setState(() {
      _overview = overview;
      _loadFailed = overview == null;
    });
  }

  /// The API returns at most 1000 rows per request without saying so, hence
  /// the paging. Oldest first, so a new entry cannot shift the pages.
  Future<Rows> _fetchAll(String table, String columns, DateTime today, int length) async {
    const pageSize = 500;
    final from = Overview.startFor(today, length).toUtc().toIso8601String();
    final until = DateTime(today.year, today.month, today.day + 1).toUtc().toIso8601String();
    final all = <Map<String, dynamic>>[];
    while (true) {
      final page = await supabase
          .from(table)
          .select(columns)
          .eq('patient_id', widget.patientId)
          .gte('logged_at', from)
          .lt('logged_at', until)
          .order('logged_at', ascending: true)
          .order('id', ascending: true)
          .range(all.length, all.length + pageSize - 1);
      all.addAll(page);
      if (page.length < pageSize) return all;
    }
  }

  void _changeLength(int length) {
    if (length == _length) return;
    _length = length;
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Wrap(
            spacing: 8,
            children: [
              for (final length in [7, 30, 90])
                ChoiceChip(
                  label: Text('$length gün'),
                  selected: _length == length,
                  onSelected: (_) => _changeLength(length),
                ),
            ],
          ),
        ),
        Expanded(child: _buildBody()),
      ],
    );
  }

  Widget _buildBody() {
    final overview = _overview;
    if (_loadFailed) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Kayıtlar yüklenemedi. İnternet bağlantınızı kontrol edin.'),
            TextButton(onPressed: _load, child: const Text('Tekrar dene')),
          ],
        ),
      );
    }
    if (overview == null) return const Center(child: CircularProgressIndicator());

    final missing = [
      for (final descriptor in activityCategories)
        if (overview.trends[descriptor.id]!.isEmpty) descriptor.label,
    ];
    if (missing.length == activityCategories.length) {
      return Center(child: Text('Son ${overview.length} günde kayıt yok.'));
    }
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: ListView(
          // Cards keep their selected day only as long as the period stays.
          key: ValueKey(overview),
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          children: [
            const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: Text(
                'Bir günü görmek için grafiğe dokunun. Kayıt girilmeyen günler boş görünür '
                've ortalamaya katılmaz. Bugün henüz bitmediği için günlük ortalamaya dahil değildir.',
                style: TextStyle(fontSize: 13),
              ),
            ),
            for (final descriptor in activityCategories)
              if (!overview.trends[descriptor.id]!.isEmpty)
                _CategoryCard(
                  descriptor: descriptor,
                  children: descriptor.id == ActivityCategoryId.vitals
                      ? _vitalSections(overview, descriptor.color)
                      : [_dailySection(overview, descriptor)],
                ),
            if (missing.isNotEmpty)
              Text('Bu dönemde kayıt yok: ${missing.join(', ')}', style: const TextStyle(fontSize: 13)),
            const MedicalNotice(),
          ],
        ),
      ),
    );
  }

  Widget _dailySection(Overview overview, ActivityCategoryDescriptor descriptor) {
    final trend = overview.trends[descriptor.id]!;
    final isPortion = descriptor.id == ActivityCategoryId.nutrition;
    final (unit, noAmount) = switch (descriptor.id) {
      ActivityCategoryId.medication => ('doz', ''),
      ActivityCategoryId.fluid || ActivityCategoryId.urine => ('ml', ''),
      ActivityCategoryId.bowel => ('kez', ''),
      ActivityCategoryId.nutrition => ('', 'porsiyon girilmemiş'),
      _ => ('dk', 'süre girilmemiş'),
    };
    String amount(double value, {int decimals = 0}) => isPortion
        ? 'porsiyon %${formatNumber(value)}'
        : '${formatNumber(value, decimals: decimals)} $unit';

    final totals = [for (final day in trend.days) ?day.total];
    final portions = [for (final day in trend.days) ?day.average];
    final lastDay = overview.dayAt(trend.days.lastIndexWhere((day) => day.entries > 0));
    final headline = totals.isEmpty
        ? '${noAmount[0].toUpperCase()}${noAmount.substring(1)}'
        : switch (descriptor.id) {
            ActivityCategoryId.nutrition =>
              'Ortalama ${amount(portions.reduce((a, b) => a + b) / portions.length)}',
            ActivityCategoryId.medication ||
            ActivityCategoryId.fluid ||
            ActivityCategoryId.urine =>
              'Günde ortalama ${amount(trend.dailyAverage!, decimals: unit == 'doz' ? 1 : 0)}',
            ActivityCategoryId.bowel =>
              'Toplam ${amount(totals.reduce((a, b) => a + b))}, son: ${shortDate(lastDay)}',
            _ => 'Toplam ${amount(totals.reduce((a, b) => a + b))}',
          };
    final rating = trend.averageRating;
    final logged = [
      for (final (index, day) in trend.days.indexed)
        if (day.entries > 0) (index, isPortion ? day.average : day.total),
    ];
    return _TrendSection(
      overview: overview,
      headline: headline,
      detail: [
        '${overview.length} günün ${trend.daysWithEntries} gününde kayıt var',
        if (rating != null) '${formatNumber(rating, decimals: 1)} yıldız',
      ].join(' · '),
      color: descriptor.color,
      top: isPortion ? 100 : null,
      marks: [for (final (index, value) in logged) TrendMark(index + 0.5, value)],
      describe: (i) {
        final (index, value) = logged[i];
        return (shortDate(overview.dayAt(index)), value == null ? noAmount : amount(value));
      },
      onOpenDay: widget.onOpenDay,
    );
  }

  List<Widget> _vitalSections(Overview overview, Color color) {
    Widget section(
      List<VitalPoint> points, {
      required String title,
      required String headline,
      required double minSpan,
      required String Function(VitalPoint point) format,
      Color? secondColor,
    }) {
      final startUtc = DateTime.utc(overview.start.year, overview.start.month, overview.start.day);
      String two(int value) => value.toString().padLeft(2, '0');
      return _TrendSection(
        overview: overview,
        title: title,
        headline: headline,
        detail: '${points.length} ölçüm',
        color: color,
        secondColor: secondColor,
        isLine: true,
        minSpan: minSpan,
        marks: [
          for (final point in points)
            TrendMark(
              DateTime.utc(point.time.year, point.time.month, point.time.day, point.time.hour,
                          point.time.minute)
                      .difference(startUtc)
                      .inMinutes /
                  Duration.minutesPerDay,
              point.value,
              point.second,
            ),
        ],
        describe: (i) {
          final time = points[i].time;
          return ('${shortDate(time)} ${two(time.hour)}:${two(time.minute)}', format(points[i]));
        },
        onOpenDay: widget.onOpenDay,
      );
    }

    String average(Iterable<double> values) =>
        formatNumber(values.reduce((a, b) => a + b) / values.length);
    String range(List<VitalPoint> points, {int decimals = 0}) {
      final values = [for (final point in points) point.value]..sort();
      return '${formatNumber(values.first, decimals: decimals)}–'
          '${formatNumber(values.last, decimals: decimals)}';
    }

    final pressure = overview.bloodPressure;
    final pulse = overview.pulse;
    final temperature = overview.temperature;
    return [
      if (pressure.isNotEmpty)
        section(
          pressure,
          title: 'Tansiyon (mmHg)',
          headline: 'Ortalama ${average(pressure.map((p) => p.value))}/'
              '${average(pressure.map((p) => p.second!))}',
          minSpan: 60,
          secondColor: _diastolicColor,
          format: (point) => '${formatNumber(point.value)}/${formatNumber(point.second!)}',
        ),
      if (pulse.isNotEmpty)
        section(
          pulse,
          title: 'Nabız (dakikada)',
          headline: 'Ortalama ${average(pulse.map((p) => p.value))}, aralık ${range(pulse)}',
          minSpan: 30,
          format: (point) => formatNumber(point.value),
        ),
      if (temperature.isNotEmpty)
        section(
          temperature,
          title: 'Ateş (°C)',
          headline: 'Aralık ${range(temperature, decimals: 1)}',
          minSpan: 3,
          format: (point) => '${formatNumber(point.value, decimals: 1)}°C',
        ),
    ];
  }
}

class _CategoryCard extends StatelessWidget {
  final ActivityCategoryDescriptor descriptor;
  final List<Widget> children;

  const _CategoryCard({required this.descriptor, required this.children});

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Colors.white,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 14),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.cardBorder),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(descriptor.icon, color: descriptor.color, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    descriptor.label,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            for (final (index, child) in children.indexed) ...[
              if (index > 0) const Divider(height: 28) else const SizedBox(height: 8),
              child,
            ],
          ],
        ),
      ),
    );
  }
}

/// A headline with its chart. Selecting a mark replaces the headline by that
/// day's value and offers to open the day.
class _TrendSection extends StatefulWidget {
  final Overview overview;
  final String? title;
  final String headline;
  final String detail;
  final Color color;
  final Color? secondColor;
  final bool isLine;
  final double? top;
  final double minSpan;
  final List<TrendMark> marks;

  /// Date and value of a mark.
  final (String, String) Function(int index) describe;
  final ValueChanged<DateTime> onOpenDay;

  const _TrendSection({
    required this.overview,
    required this.headline,
    required this.detail,
    required this.color,
    required this.marks,
    required this.describe,
    required this.onOpenDay,
    this.title,
    this.secondColor,
    this.isLine = false,
    this.top,
    this.minSpan = 1,
  });

  @override
  State<_TrendSection> createState() => _TrendSectionState();
}

class _TrendSectionState extends State<_TrendSection> {
  int? _selected;

  @override
  Widget build(BuildContext context) {
    final selected = _selected;
    final (detail, headline) =
        selected == null ? (widget.detail, widget.headline) : widget.describe(selected);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.title != null) Text(widget.title!),
        ConstrainedBox(
          // The height of the button, so selecting does not move the chart.
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(headline, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    Text(detail, style: const TextStyle(fontSize: 12)),
                  ],
                ),
              ),
              if (selected != null)
                TextButton(
                  onPressed: () => widget
                      .onOpenDay(widget.overview.dayAt(widget.marks[selected].x.floor())),
                  child: const Text('Günü aç'),
                ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        TrendChart(
          start: widget.overview.start,
          days: widget.overview.length,
          marks: widget.marks,
          isLine: widget.isLine,
          color: widget.color,
          secondColor: widget.secondColor,
          top: widget.top,
          minSpan: widget.minSpan,
          selected: selected,
          onSelect: (index) => setState(() => _selected = index),
          semanticsLabel: '${widget.title ?? ''} ${widget.headline}. ${widget.detail}',
        ),
        if (widget.secondColor != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Wrap(
              spacing: 16,
              children: [
                _legend(widget.color, 'Büyük tansiyon'),
                _legend(widget.secondColor!, 'Küçük tansiyon'),
              ],
            ),
          ),
      ],
    );
  }

  Widget _legend(Color color, String label) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.circle, size: 10, color: color),
          const SizedBox(width: 6),
          Text(label, style: const TextStyle(fontSize: 12)),
        ],
      );
}
