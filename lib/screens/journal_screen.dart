import 'package:flutter/material.dart';

import '../config/activity_categories.dart';
import '../config/app_colors.dart';
import '../config/drinks.dart';
import '../config/request_helpers.dart';
import '../main.dart' show supabase;
import '../models/entries.dart';
import '../models/journal_entry.dart';
import '../models/medication_logs.dart';
import '../models/patient.dart';
import '../widgets/star_rating.dart';
import 'log_today_screen.dart' show formatTurkishDate;
import 'overview_tab.dart';

/// Reports: the entries of one day, or the trends of [OverviewTab].
///
/// Günlük (Journal) — Supabase-backed, all 9 categories, same tile order
/// as "Bugünü Kaydet". Replaces the old in-memory `_logs`/`ActivityLog`
/// list, which never persisted across reloads.
class JournalScreen extends StatefulWidget {
  final RemotePatient? selectedPatient;

  const JournalScreen({super.key, this.selectedPatient});

  @override
  State<JournalScreen> createState() => _JournalScreenState();
}

class _JournalScreenState extends State<JournalScreen> {
  DateTime _selectedDay = DateTime.now();
  Map<ActivityCategoryId, List<JournalEntry>> _entriesByCategory = {};
  bool _isLoading = true;
  bool _loadFailed = false;
  bool _showOverview = false;
  bool _overviewOpened = false;
  bool _isDeleting = false;

  /// Raised when entries change, so that the overview loads them again.
  int _revision = 0;

  @override
  void initState() {
    super.initState();
    _loadJournalEntries(_selectedDay);
  }

  String? get _patientId => widget.selectedPatient?.id;

  void _changeDay(int deltaDays) {
    setState(() => _selectedDay = _selectedDay.add(Duration(days: deltaDays)));
    _loadJournalEntries(_selectedDay);
  }

  void _openDay(DateTime day) {
    setState(() {
      _selectedDay = day;
      _showOverview = false;
    });
    _loadJournalEntries(day);
  }

  Future<void> _loadJournalEntries(DateTime day) async {
    final patientId = _patientId;
    if (patientId == null) {
      setState(() => _isLoading = false);
      return;
    }

    setState(() => _isLoading = true);
    Map<ActivityCategoryId, List<JournalEntry>>? entries;
    try {
      entries = await _fetchEntries(patientId, day).timeout(requestTimeout);
    } catch (error) {
      debugPrint('Günlük kayıtlar yüklenemedi: $error');
    }
    // Ignore a late answer for a day the user has already moved away from.
    if (!mounted || day != _selectedDay) return;
    setState(() {
      _entriesByCategory = entries ?? {};
      _loadFailed = entries == null;
      _isLoading = false;
    });
  }

  Future<Map<ActivityCategoryId, List<JournalEntry>>> _fetchEntries(
    String patientId,
    DateTime day,
  ) async {
    final startOfDay = DateTime(day.year, day.month, day.day).toUtc().toIso8601String();
    final startOfNextDay =
        DateTime(day.year, day.month, day.day + 1).toUtc().toIso8601String();

    final result = <ActivityCategoryId, List<JournalEntry>>{};

    Future<List<Map<String, dynamic>>> rowsFor(String table, String columns) async {
      return await supabase
          .from(table)
          .select('id, $columns')
          .eq('patient_id', patientId)
          .gte('logged_at', startOfDay)
          .lt('logged_at', startOfNextDay)
          .order('logged_at', ascending: false);
    }

    final medDescriptor = activityCategories.firstWhere((d) => d.id == ActivityCategoryId.medication);
    final medRows = await rowsFor(
      'medication_logs',
      'medication_id, status, rating, notes, logged_at, medication_name, dosage',
    );
    result[ActivityCategoryId.medication] = activeDoseLogs(medRows).map((row) {
      final name = row['medication_name'] as String?;
      final title = name != null ? '$name ${row['dosage']}' : 'İlaç verildi';
      return JournalEntry(
        id: row['id'] as String,
        table: 'medication_logs',
        time: DateTime.parse(row['logged_at'] as String).toLocal(),
        title: title,
        rating: row['rating'] as int?,
        notes: row['notes'] as String?,
        categoryId: ActivityCategoryId.medication,
        color: medDescriptor.color,
        icon: medDescriptor.icon,
      );
    }).toList();

    final fluidDescriptor = activityCategories.firstWhere((d) => d.id == ActivityCategoryId.fluid);
    final fluidRows = await rowsFor('fluid_entries', 'amount_ml, type, rating, notes, logged_at');
    result[ActivityCategoryId.fluid] = fluidRows.map((row) {
      return JournalEntry(
        id: row['id'] as String,
        table: 'fluid_entries',
        time: DateTime.parse(row['logged_at'] as String).toLocal(),
        title: describeDrink(row['type'] as String, row['amount_ml'] as int),
        rating: row['rating'] as int?,
        notes: row['notes'] as String?,
        categoryId: ActivityCategoryId.fluid,
        color: fluidDescriptor.color,
        icon: fluidDescriptor.icon,
      );
    }).toList();

    final urineDescriptor = activityCategories.firstWhere((d) => d.id == ActivityCategoryId.urine);
    final urineRows = await rowsFor('urine_entries', 'amount_ml, status, rating, notes, logged_at');
    result[ActivityCategoryId.urine] = urineRows.map((row) {
      // Older entries still have an amount.
      final amount = row['amount_ml'] as int?;
      return JournalEntry(
        id: row['id'] as String,
        table: 'urine_entries',
        time: DateTime.parse(row['logged_at'] as String).toLocal(),
        title: [row['status'] as String, if (amount != null) '$amount ml'].join(' · '),
        rating: row['rating'] as int?,
        notes: row['notes'] as String?,
        categoryId: ActivityCategoryId.urine,
        color: urineDescriptor.color,
        icon: urineDescriptor.icon,
      );
    }).toList();

    final nutritionDescriptor =
        activityCategories.firstWhere((d) => d.id == ActivityCategoryId.nutrition);
    final nutritionRows =
        await rowsFor('nutrition_entries', 'rating, meal_type, portion_percent, notes, logged_at');
    result[ActivityCategoryId.nutrition] = nutritionRows.map((row) {
      final entry = NutritionEntry.fromMap(row);
      final detail = [
        if (entry.mealType != null) entry.mealType,
        if (entry.portionPercent != null) '%${entry.portionPercent}',
      ].join(' · ');
      return JournalEntry(
        id: row['id'] as String,
        table: 'nutrition_entries',
        time: entry.loggedAt ?? DateTime.now(),
        title: detail.isEmpty ? 'Beslenme kaydı' : detail,
        rating: entry.rating,
        notes: entry.notes,
        categoryId: ActivityCategoryId.nutrition,
        color: nutritionDescriptor.color,
        icon: nutritionDescriptor.icon,
      );
    }).toList();

    final bowelDescriptor = activityCategories.firstWhere((d) => d.id == ActivityCategoryId.bowel);
    final bowelRows = await rowsFor('bowel_entries', 'rating, consistency, notes, logged_at');
    result[ActivityCategoryId.bowel] = bowelRows.map((row) {
      final entry = BowelEntry.fromMap(row);
      return JournalEntry(
        id: row['id'] as String,
        table: 'bowel_entries',
        time: entry.loggedAt ?? DateTime.now(),
        title: entry.consistency ?? 'Dışkılama kaydı',
        rating: entry.rating,
        notes: entry.notes,
        categoryId: ActivityCategoryId.bowel,
        color: bowelDescriptor.color,
        icon: bowelDescriptor.icon,
      );
    }).toList();

    final vitalsDescriptor = activityCategories.firstWhere((d) => d.id == ActivityCategoryId.vitals);
    final vitalsRows = await rowsFor(
      'vitals_entries',
      'rating, temperature_c, pulse_bpm, bp_systolic, bp_diastolic, notes, logged_at',
    );
    result[ActivityCategoryId.vitals] = vitalsRows.map((row) {
      final entry = VitalsEntry.fromMap(row);
      return JournalEntry(
        id: row['id'] as String,
        table: 'vitals_entries',
        time: entry.loggedAt ?? DateTime.now(),
        title: entry.summary.isEmpty ? 'Vital ölçüm' : entry.summary,
        rating: entry.rating,
        notes: entry.notes,
        categoryId: ActivityCategoryId.vitals,
        color: vitalsDescriptor.color,
        icon: vitalsDescriptor.icon,
      );
    }).toList();

    final activityRows =
        await rowsFor('activity_entries', 'category, rating, duration_minutes, notes, logged_at');
    for (final categoryId in [
      ActivityCategoryId.physical,
      ActivityCategoryId.mental,
      ActivityCategoryId.social,
    ]) {
      final descriptor = activityCategories.firstWhere((d) => d.id == categoryId);
      final dbCategory = descriptor.activityDbCategory!;
      result[categoryId] = activityRows
          .where((row) => row['category'] == dbCategory.dbValue)
          .map((row) {
        final entry = ActivityEntry.fromMap(row);
        return JournalEntry(
          id: row['id'] as String,
          table: 'activity_entries',
          time: entry.loggedAt ?? DateTime.now(),
          title: entry.durationMinutes != null ? '${entry.durationMinutes} dk' : descriptor.label,
          rating: entry.rating,
          notes: entry.notes,
          categoryId: categoryId,
          color: descriptor.color,
          icon: descriptor.icon,
        );
      }).toList();
    }

    return result;
  }

  Future<void> _deleteEntry(JournalEntry entry) async {
    final isDose = entry.categoryId == ActivityCategoryId.medication;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Kayıt silinsin mi?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${formatTurkishDate(entry.time)}, ${entry.formattedTime}\n${entry.title}',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            Text(
              isDose
                  // A dose that disappears by mistake could be given twice.
                  ? 'Bu doz verilmemiş sayılacak. İlaç gerçekten verildiyse silmeyin.'
                  : 'Kayıt raporlardan da kalkacak.',
            ),
            const SizedBox(height: 4),
            const Text('Bu işlem geri alınamaz.'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Vazgeç'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Sil', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _isDeleting = true);
    String message;
    try {
      await supabase.from(entry.table).delete().eq('id', entry.id).timeout(requestTimeout);
      message = 'Kayıt silindi.';
      if (mounted) {
        setState(() {
          _entriesByCategory[entry.categoryId]?.removeWhere((other) => other.id == entry.id);
          _revision++;
        });
      }
    } catch (error) {
      debugPrint('Kayıt silinemedi: $error');
      message = 'Kayıt silinemedi. İnternet bağlantınızı kontrol edip tekrar deneyin.';
    }
    if (!mounted) return;
    setState(() => _isDeleting = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Widget _buildEntryMenu(JournalEntry entry) {
    return PopupMenuButton<void>(
      tooltip: '${entry.formattedTime} ${entry.title}: seçenekler',
      enabled: !_isDeleting,
      icon: const Icon(Icons.more_vert, color: AppColors.mutedText),
      itemBuilder: (_) => [
        PopupMenuItem(
          onTap: () => _deleteEntry(entry),
          child: const Row(
            children: [
              Icon(Icons.delete_outline, color: Colors.red),
              SizedBox(width: 12),
              Text('Sil', style: TextStyle(color: Colors.red)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCategorySection(ActivityCategoryDescriptor descriptor) {
    final entries = _entriesByCategory[descriptor.id] ?? const [];
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 14),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.cardBorder),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(descriptor.icon, color: descriptor.color, size: 20),
                const SizedBox(width: 8),
                Text(
                  descriptor.label,
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: descriptor.color),
                ),
              ],
            ),
            const Divider(height: 18),
            if (entries.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 6.0),
                child: Text(
                  'Bu kategoride kayıt yok.',
                  style: TextStyle(color: AppColors.mutedText, fontSize: 13),
                ),
              )
            else
              Column(
                children: entries.map((entry) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6.0),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 44,
                          child: Text(
                            entry.formattedTime,
                            style: const TextStyle(
                                color: AppColors.mutedText, fontWeight: FontWeight.bold, fontSize: 12),
                          ),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(entry.title,
                                  style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14)),
                              const SizedBox(height: 2),
                              StarRatingDisplay(rating: entry.rating, size: 13, color: descriptor.color),
                              if (entry.notes != null && entry.notes!.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 2.0),
                                  child: Text(
                                    entry.notes!,
                                    style: const TextStyle(
                                        fontSize: 12, color: AppColors.mutedText, fontStyle: FontStyle.italic),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        _buildEntryMenu(entry),
                      ],
                    ),
                  );
                }).toList(),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        foregroundColor: AppColors.bodyText,
        title: Text(
          widget.selectedPatient?.fullName ?? 'Günlük',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.bodyText),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            child: SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: false, icon: Icon(Icons.today), label: Text('Günlük')),
                ButtonSegment(value: true, icon: Icon(Icons.bar_chart), label: Text('Genel Bakış')),
              ],
              selected: {_showOverview},
              onSelectionChanged: (selection) => setState(() {
                _showOverview = selection.single;
                _overviewOpened = _overviewOpened || _showOverview;
              }),
            ),
          ),
          Expanded(
            // Both stay alive, so returning from a day keeps the period.
            child: IndexedStack(
              index: _showOverview ? 1 : 0,
              sizing: StackFit.expand,
              children: [
                _buildDailyView(),
                if (_overviewOpened && widget.selectedPatient != null)
                  OverviewTab(
                    patient: widget.selectedPatient!,
                    revision: _revision,
                    onOpenDay: _openDay,
                  )
                else
                  const SizedBox(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDailyView() {
    return Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  icon: const Icon(Icons.chevron_left),
                  onPressed: () => _changeDay(-1),
                ),
                Text(
                  formatTurkishDate(_selectedDay),
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppColors.bodyText),
                ),
                IconButton(
                  icon: const Icon(Icons.chevron_right),
                  onPressed: () => _changeDay(1),
                ),
              ],
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _loadFailed
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text('Kayıtlar yüklenemedi. İnternet bağlantınızı kontrol edin.'),
                            TextButton(
                              onPressed: () => _loadJournalEntries(_selectedDay),
                              child: const Text('Tekrar dene'),
                            ),
                          ],
                        ),
                      )
                    : ListView(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    children: activityCategories.map(_buildCategorySection).toList(),
                  ),
          ),
        ],
      );
  }
}
