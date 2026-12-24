import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../config/activity_categories.dart';
import '../config/app_colors.dart';
import '../config/request_helpers.dart';
import '../main.dart' show supabase;
import '../models/entries.dart';
import '../models/medication.dart';
import '../models/medication_logs.dart';
import '../models/patient.dart';
import '../widgets/star_rating.dart';
import 'entries/activity_entry_dialog.dart';
import 'entries/bowel_entry_dialog.dart';
import 'entries/fluid_entry_dialog.dart';
import 'entries/medication_entry_dialog.dart';
import 'entries/nutrition_entry_dialog.dart';
import 'entries/urine_entry_dialog.dart';
import 'entries/vitals_entry_dialog.dart';
import 'journal_screen.dart';
import 'medication_manager_screen.dart';
import 'patient_detail_screen.dart';

const _monthNames = [
  'Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran',
  'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık',
];

String formatTurkishDate(DateTime date) => '${date.day} ${_monthNames[date.month - 1]} ${date.year}';

/// Status of a single category tile for "today" — a pure read-time filter
/// over `logged_at`, per the implementation plan. `rating == null` means
/// nothing was logged today (the tile's default/empty rendering).
class CategoryTodayStatus {
  final int? rating;
  final String? detail;

  const CategoryTodayStatus({this.rating, this.detail});

  bool get hasEntry => rating != null;
}

/// "Bugünü Kaydet" — the app's sole landing screen after patient selection.
/// Absorbs what used to be a separate Home screen; no bottom navigation.
class LogTodayScreen extends StatefulWidget {
  final RemotePatient? selectedPatient;

  const LogTodayScreen({super.key, this.selectedPatient});

  @override
  State<LogTodayScreen> createState() => _LogTodayScreenState();
}

class _LogTodayScreenState extends State<LogTodayScreen> {
  late RemotePatient? _patient = widget.selectedPatient;
  List<Medication> _medications = [];
  Map<ActivityCategoryId, CategoryTodayStatus> _todayStatus = {};
  bool _isLoadingStatus = true;
  bool _statusLoadFailed = false;
  bool _isOpeningMedications = false;

  @override
  void initState() {
    super.initState();
    _loadTodayCategoryStatus();
  }

  String? get _patientId => widget.selectedPatient?.id;

  /// Loads active medications together with today's given/pending state.
  /// Returns `false` if either query fails, leaving the current list untouched,
  /// so a failed load is never mistaken for "no dose given today".
  Future<bool> _loadMedications() async {
    final patientId = _patientId;
    if (patientId == null) return false;
    try {
      final rows = await supabase
          .from('medications')
          .select('id, name, dosage, scheduled_time, meal_timing')
          .eq('patient_id', patientId)
          .eq('is_active', true)
          .order('scheduled_time', ascending: true)
          .timeout(requestTimeout);

      final now = DateTime.now();
      final logs = await supabase
          .from('medication_logs')
          .select('medication_id, status, logged_at, medication_name, dosage')
          .eq('patient_id', patientId)
          .gte('logged_at', DateTime(now.year, now.month, now.day).toUtc().toIso8601String())
          .lt('logged_at', DateTime(now.year, now.month, now.day + 1).toUtc().toIso8601String())
          .order('logged_at', ascending: false)
          .timeout(requestTimeout);
      final latestDose = <String, Map<String, dynamic>>{};
      for (final log in activeDoseLogs(logs)) {
        latestDose.putIfAbsent(log['medication_id'] as String, () => log);
      }

      if (mounted) {
        setState(() {
          _medications = rows.map((row) {
            final medication = Medication.fromMap(row);
            final dose = latestDose[medication.id];
            if (dose != null) {
              medication.isTaken = true;
              medication.takenAs = '${dose['medication_name']} ${dose['dosage']}';
              medication.takenTime =
                  _formatTime(DateTime.parse(dose['logged_at'] as String).toLocal());
            }
            return medication;
          }).toList();
        });
      }
      return true;
    } catch (error) {
      debugPrint('İlaçlar yüklenemedi: $error');
      return false;
    }
  }

  String _formatTime(DateTime time) =>
      '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';

  /// One read-time query per backing table, filtered to
  /// `[start of today, start of tomorrow)` in local time — nothing is ever
  /// overwritten, so history stays intact; only "today" status resets.
  /// Never throws: on failure the last known status stays and a retry banner
  /// is shown.
  Future<void> _loadTodayCategoryStatus() async {
    final patientId = _patientId;
    if (patientId == null) {
      setState(() => _isLoadingStatus = false);
      return;
    }
    try {
      final status = await _fetchTodayStatus(patientId).timeout(requestTimeout);
      if (!mounted) return;
      setState(() {
        _todayStatus = status;
        _statusLoadFailed = false;
        _isLoadingStatus = false;
      });
    } catch (error) {
      debugPrint('Bugünkü durum yüklenemedi: $error');
      if (!mounted) return;
      setState(() {
        _statusLoadFailed = true;
        _isLoadingStatus = false;
      });
    }
  }

  Future<Map<ActivityCategoryId, CategoryTodayStatus>> _fetchTodayStatus(String patientId) async {
    final now = DateTime.now();
    final startOfDay = DateTime(now.year, now.month, now.day).toUtc().toIso8601String();
    final startOfTomorrow =
        DateTime(now.year, now.month, now.day + 1).toUtc().toIso8601String();

    Future<List<Map<String, dynamic>>> todayRows(String table, String columns) async {
      return await supabase
          .from(table)
          .select(columns)
          .eq('patient_id', patientId)
          .gte('logged_at', startOfDay)
          .lt('logged_at', startOfTomorrow)
          .order('logged_at', ascending: false);
    }

    final [medRows, fluidRows, urineRows, nutritionRows, bowelRows, vitalsRows, activityRows] =
        await Future.wait([
      todayRows('medication_logs', 'medication_id, status, rating, logged_at'),
      todayRows('fluid_entries', 'rating, logged_at'),
      todayRows('urine_entries', 'rating, logged_at'),
      todayRows('nutrition_entries', 'rating, logged_at'),
      todayRows('bowel_entries', 'rating, logged_at'),
      todayRows(
        'vitals_entries',
        'id, rating, temperature_c, pulse_bpm, bp_systolic, bp_diastolic, logged_at',
      ),
      todayRows('activity_entries', 'category, rating, logged_at'),
    ]);

    final status = <ActivityCategoryId, CategoryTodayStatus>{};

    // Newest entry wins; entries from before ratings existed have none.
    void setRating(ActivityCategoryId id, Iterable<Map<String, dynamic>> rows) {
      if (rows.isEmpty) return;
      status[id] = CategoryTodayStatus(rating: rows.first['rating'] as int?);
    }

    setRating(ActivityCategoryId.medication, activeDoseLogs(medRows));
    setRating(ActivityCategoryId.fluid, fluidRows);
    setRating(ActivityCategoryId.urine, urineRows);
    setRating(ActivityCategoryId.nutrition, nutritionRows);
    setRating(ActivityCategoryId.bowel, bowelRows);

    if (vitalsRows.isNotEmpty) {
      final entry = VitalsEntry.fromMap(vitalsRows.first);
      status[ActivityCategoryId.vitals] =
          CategoryTodayStatus(rating: entry.rating, detail: entry.summary);
    }

    for (final category in ActivityCategory.values) {
      final id = switch (category) {
        ActivityCategory.physical => ActivityCategoryId.physical,
        ActivityCategory.mental => ActivityCategoryId.mental,
        ActivityCategory.social => ActivityCategoryId.social,
      };
      setRating(id, activityRows.where((row) => row['category'] == category.dbValue));
    }
    return status;
  }

  Future<String?> _markMedicationTaken(Medication medication, int rating, String? notes) {
    return _logDose(medication, status: 'taken', rating: rating, notes: notes);
  }

  Future<String?> _cancelMedicationTaken(Medication medication) {
    return _logDose(medication, status: 'cancelled');
  }

  /// Returns an error message to show, or `null` once the log is saved.
  Future<String?> _logDose(
    Medication medication, {
    required String status,
    int? rating,
    String? notes,
  }) async {
    final patientId = _patientId;
    if (patientId == null) return null;
    final loggedAt = DateTime.now();
    try {
      await supabase.from('medication_logs').insert({
        'patient_id': patientId,
        'medication_id': medication.id,
        // The record keeps what the caregiver saw, whatever is edited later.
        'medication_name': medication.name,
        'dosage': medication.dosage,
        'planned_time': medication.plannedTime,
        'status': status,
        'rating': rating,
        'notes': notes,
        'logged_at': loggedAt.toUtc().toIso8601String(),
        'logged_by': supabase.auth.currentUser!.id,
      }).timeout(requestTimeout);
    } catch (error) {
      return saveErrorMessage(error);
    }
    medication.isTaken = status == 'taken';
    medication.takenTime = medication.isTaken ? _formatTime(loggedAt) : null;
    medication.takenAs = medication.isTaken ? medication.label : null;
    _loadTodayCategoryStatus();
    return null;
  }

  /// Opens the medication page and returns to the dose dialog afterwards.
  Future<void> _manageMedications(ActivityCategoryDescriptor descriptor) async {
    final patientId = _patientId;
    if (patientId == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => MedicationManagerScreen(patientId: patientId)),
    );
    if (mounted) await _openCategoryDialog(descriptor);
  }

  Future<void> _openCategoryDialog(ActivityCategoryDescriptor descriptor) async {
    final patientId = _patientId;
    if (patientId == null) return;

    switch (descriptor.id) {
      case ActivityCategoryId.medication:
        // Refresh first: another caregiver may have given a dose, or the day
        // may have changed since this screen was opened.
        if (_isOpeningMedications) return;
        _isOpeningMedications = true;
        final loaded = await _loadMedications();
        _isOpeningMedications = false;
        if (!mounted) return;
        if (!loaded) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('İlaç durumu yüklenemedi. Bağlantınızı kontrol edip tekrar deneyin.'),
            ),
          );
          return;
        }
        await showMedicationEntryDialog(
          context,
          medications: _medications,
          onMarkTaken: _markMedicationTaken,
          onCancelTaken: _cancelMedicationTaken,
          onManageMedications: () => _manageMedications(descriptor),
        );
        break;
      case ActivityCategoryId.vitals:
        await showVitalsEntryDialog(
          context,
          patientId: patientId,
          onSaved: _loadTodayCategoryStatus,
        );
        break;
      case ActivityCategoryId.nutrition:
        await showNutritionEntryDialog(
          context,
          patientId: patientId,
          onSaved: _loadTodayCategoryStatus,
        );
        break;
      case ActivityCategoryId.fluid:
        await showFluidEntryDialog(
          context,
          patientId: patientId,
          onSaved: _loadTodayCategoryStatus,
        );
        break;
      case ActivityCategoryId.urine:
        await showUrineEntryDialog(
          context,
          patientId: patientId,
          onSaved: _loadTodayCategoryStatus,
        );
        break;
      case ActivityCategoryId.bowel:
        await showBowelEntryDialog(
          context,
          patientId: patientId,
          onSaved: _loadTodayCategoryStatus,
        );
        break;
      case ActivityCategoryId.physical:
      case ActivityCategoryId.mental:
      case ActivityCategoryId.social:
        await showActivityEntryDialog(
          context,
          patientId: patientId,
          descriptor: descriptor,
          onSaved: _loadTodayCategoryStatus,
        );
        break;
    }
  }

  Widget _buildCategoryTile(ActivityCategoryDescriptor descriptor, {required double scale}) {
    final status = _todayStatus[descriptor.id];
    final hasEntry = status?.hasEntry ?? false;

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _openCategoryDialog(descriptor),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.cardBorder),
          ),
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 56 * scale,
                      height: 56 * scale,
                      decoration: BoxDecoration(color: descriptor.tint, shape: BoxShape.circle),
                      child: Icon(descriptor.icon, color: descriptor.color, size: 28 * scale),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      descriptor.label,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13.5,
                        color: AppColors.bodyText,
                        height: 1.15,
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  StarRatingDisplay(rating: status?.rating, size: 15 * scale, color: descriptor.color),
                  const SizedBox(height: 3),
                  if (hasEntry)
                    Text(
                      (status?.detail?.isNotEmpty ?? false) ? status!.detail! : ' ',
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        color: descriptor.color,
                        fontWeight: FontWeight.bold,
                        height: 1.15,
                      ),
                    )
                  else
                    const Text(
                      'Günlük veri girişi yapılmadı',
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11, color: AppColors.mutedText, height: 1.15),
                    ),
                ],
              ),
            ],
          ),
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
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _patient?.fullName ?? '',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: AppColors.bodyText,
                  ),
            ),
            Text(
              formatTurkishDate(DateTime.now()),
              style: const TextStyle(fontSize: 12, color: AppColors.mutedText),
            ),
          ],
        ),
        actions: [
          if (_patient != null)
            IconButton(
              tooltip: 'Hasta bilgileri',
              icon: const Icon(Icons.info_outline),
              onPressed: () async {
                final updated = await Navigator.of(context).push(
                  MaterialPageRoute<RemotePatient>(
                    builder: (_) => PatientDetailScreen(patient: _patient!),
                  ),
                );
                if (updated != null && mounted) setState(() => _patient = updated);
              },
            ),
          IconButton(
            tooltip: 'Geçmiş / Raporlar',
            icon: const Icon(Icons.history),
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => JournalScreen(selectedPatient: _patient),
                ),
              );
              // Entries can be deleted there.
              if (mounted) await _loadTodayCategoryStatus();
            },
          ),
          IconButton(
            tooltip: 'Hasta değiştir',
            icon: const Icon(Icons.people),
            onPressed: () {
              // Back to the list at the root. A second list on top of it would
              // stay visible after signing out.
              Navigator.of(context).popUntil((route) => route.isFirst);
            },
          ),
        ],
      ),
      body: _isLoadingStatus
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                if (_statusLoadFailed) _buildLoadErrorBanner(),
                Expanded(child: _buildCategoryGrid()),
              ],
            ),
    );
  }

  Widget _buildLoadErrorBanner() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: [
          const Icon(Icons.cloud_off, color: Colors.red, size: 20),
          const SizedBox(width: 8),
          const Expanded(
            child: Text(
              'Bugünkü kayıtlar yüklenemedi, görünen bilgiler eksik olabilir.',
              style: TextStyle(color: Colors.red, fontSize: 13),
            ),
          ),
          TextButton(
            onPressed: _loadTodayCategoryStatus,
            child: const Text('Tekrar dene'),
          ),
        ],
      ),
    );
  }

  /// Three rows that fill the available height. On short screens the tiles keep
  /// their minimum height and the grid scrolls instead.
  Widget _buildCategoryGrid() {
    const spacing = 10.0;
    const padding = EdgeInsets.fromLTRB(12, 8, 12, 12);
    return SafeArea(
      top: false,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final available = constraints.maxHeight - padding.vertical - 2 * spacing;
          final tileHeight = math.min(math.max((available / 3).floorToDouble(), 190.0), 300.0);
          return GridView.builder(
            padding: padding,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisSpacing: spacing,
              crossAxisSpacing: spacing,
              mainAxisExtent: tileHeight,
            ),
            itemCount: activityCategories.length,
            itemBuilder: (context, index) => _buildCategoryTile(
              activityCategories[index],
              scale: math.min(tileHeight / 190, 1.25),
            ),
          );
        },
      ),
    );
  }
}
