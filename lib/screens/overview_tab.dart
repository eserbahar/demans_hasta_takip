import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

import '../config/activity_categories.dart';
import '../config/app_colors.dart';
import '../config/request_helpers.dart';
import '../main.dart' show supabase;
import '../models/medication.dart';
import '../models/overview.dart';
import '../models/patient.dart';
import '../services/overview_pdf.dart';
import '../widgets/medical_notice.dart';
import '../widgets/overview_sections.dart';
import '../widgets/trend_chart.dart';

const _tables = {
  'medication_logs': 'medication_id, status, rating, logged_at',
  'vitals_entries': 'rating, temperature_c, pulse_bpm, bp_systolic, bp_diastolic, logged_at',
  'nutrition_entries': 'rating, portion_percent, logged_at',
  'fluid_entries': 'amount_ml, rating, logged_at',
  'urine_entries': 'rating, logged_at',
  'bowel_entries': 'rating, logged_at',
  'activity_entries': 'category, rating, duration_minutes, logged_at',
};

/// Trends of all categories over the last 7, 30 or 90 days.
class OverviewTab extends StatefulWidget {
  final RemotePatient patient;

  /// A new value makes the tab load the entries again.
  final int revision;

  /// Shows a day in the daily view.
  final ValueChanged<DateTime> onOpenDay;

  const OverviewTab({super.key, required this.patient,
    required this.onOpenDay,
    this.revision = 0,
  });

  @override
  State<OverviewTab> createState() => _OverviewTabState();
}

class _OverviewTabState extends State<OverviewTab> {
  int _length = 7;
  Overview? _overview;
  bool _loadFailed = false;
  bool _isExporting = false;
  int _latestLoad = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(OverviewTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.revision != widget.revision) _load();
  }

  Future<void> _load() async {
    final length = _length;
    final load = ++_latestLoad;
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
    // Ignore an answer that a newer request has overtaken.
    if (!mounted || load != _latestLoad) return;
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
          .eq('patient_id', widget.patient.id)
          .gte('logged_at', from)
          .lt('logged_at', until)
          .order('logged_at', ascending: true)
          .order('id', ascending: true)
          .range(all.length, all.length + pageSize - 1);
      all.addAll(page);
      if (page.length < pageSize) return all;
    }
  }

  /// Builds the PDF and hands it to the share sheet, or downloads it on the web.
  Future<void> _sharePdf(BuildContext buttonContext) async {
    final overview = _overview!;
    // iPads show the share sheet next to the button.
    final button = buttonContext.findRenderObject()! as RenderBox;
    final bounds = button.localToGlobal(Offset.zero) & button.size;
    final style = DefaultTextStyle.of(context).style;
    setState(() => _isExporting = true);
    try {
      final rows = await supabase
          .from('medications')
          .select('id, name, dosage, scheduled_time, meal_timing')
          .eq('patient_id', widget.patient.id)
          .eq('is_active', true)
          .order('scheduled_time', ascending: true)
          .timeout(requestTimeout);
      final now = DateTime.now();
      final bytes = await buildOverviewPdf(
        patient: widget.patient,
        overview: overview,
        medications: rows.map(Medication.fromMap).toList(),
        createdAt: now,
        textStyle: style,
      );
      // No patient name: file names show up in mail and message previews.
      final date = '${now.year}-${now.month.toString().padLeft(2, '0')}-'
          '${now.day.toString().padLeft(2, '0')}';
      await Printing.sharePdf(bytes: bytes, filename: 'bakim-ozeti-$date.pdf', bounds: bounds);
    } catch (error) {
      debugPrint('PDF oluşturulamadı: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('PDF oluşturulamadı. Lütfen tekrar deneyin.')),
        );
      }
    }
    if (mounted) setState(() => _isExporting = false);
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
            Align(
              alignment: Alignment.centerLeft,
              child: Builder(
                builder: (buttonContext) => OutlinedButton.icon(
                  onPressed: _isExporting ? null : () => _sharePdf(buttonContext),
                  icon: const Icon(Icons.picture_as_pdf),
                  label: Text(_isExporting ? 'Hazırlanıyor...' : 'PDF olarak paylaş'),
                ),
              ),
            ),
            const SizedBox(height: 12),
            for (final descriptor in activityCategories)
              if (overviewSections(overview, descriptor) case final sections
                  when sections.isNotEmpty)
                _CategoryCard(
                  descriptor: descriptor,
                  children: [
                    for (final section in sections)
                      _TrendSection(
                        overview: overview,
                        section: section,
                        onOpenDay: widget.onOpenDay,
                      ),
                  ],
                ),
            if (missing.isNotEmpty)
              Text('Bu dönemde kayıt yok: ${missing.join(', ')}', style: const TextStyle(fontSize: 13)),
            const MedicalNotice(),
          ],
        ),
      ),
    );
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
  final OverviewSection section;
  final ValueChanged<DateTime> onOpenDay;

  const _TrendSection({required this.overview, required this.section, required this.onOpenDay});

  @override
  State<_TrendSection> createState() => _TrendSectionState();
}

class _TrendSectionState extends State<_TrendSection> {
  int? _selected;

  @override
  Widget build(BuildContext context) {
    final selected = _selected;
    final section = widget.section;
    final (detail, headline) =
        selected == null ? (section.detail, section.headline) : section.describe(selected);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (section.title != null) Text(section.title!),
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
                      .onOpenDay(widget.overview.dayAt(section.marks[selected].x.floor())),
                  child: const Text('Günü aç'),
                ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        TrendChart(
          start: widget.overview.start,
          days: widget.overview.length,
          section: section,
          selected: selected,
          onSelect: (index) => setState(() => _selected = index),
        ),
        if (section.secondColor != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Wrap(
              spacing: 16,
              children: [
                _legend(section.color, 'Büyük tansiyon'),
                _legend(section.secondColor!, 'Küçük tansiyon'),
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
