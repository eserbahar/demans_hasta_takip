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
          .select('id, name, dosage, time_slot, scheduled_time')
          .eq('patient_id', patientId)
          .eq('is_active', true)
          .order('scheduled_time', ascending: true)
          .timeout(requestTimeout);

      final now = DateTime.now();
      final logs = await supabase
          .from('medication_logs')
          .select('medication_id, status, logged_at')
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
            final scheduledTime = row['scheduled_time'] as String;
            final dose = latestDose[row['id']];
            return Medication(
              id: row['id'] as String,
              name: row['name'] as String,
              dosage: row['dosage'] as String,
              timeSlot: row['time_slot'] as String,
              plannedTime: scheduledTime.substring(0, 5),
              isTaken: dose != null,
              takenTime: dose == null
                  ? null
                  : _formatTime(DateTime.parse(dose['logged_at'] as String).toLocal()),
            );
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
    _loadTodayCategoryStatus();
    return null;
  }

  void _showMedicationManagerDialog() {
    final nameController = TextEditingController();
    final dosageController = TextEditingController();
    final timeController = TextEditingController(text: '09:00');
    String selectedTimeSlot = 'Sabah';
    final timeSlots = ['Sabah', 'Öğle', 'Akşam', 'Gece'];
    bool isSaving = false;
    String? errorMessage;

    showDialog(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return Dialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: Container(
                width: MediaQuery.of(context).size.width * 0.85,
                padding: const EdgeInsets.all(16),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.medication_liquid, color: AppColors.primary),
                          SizedBox(width: 8),
                          Text('İlaç Yönetimi', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                        ],
                      ),
                      const SizedBox(height: 16),
                      const Text('Mevcut İlaçlar:',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.grey)),
                      const SizedBox(height: 6),
                      Container(
                        height: 130,
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.grey.shade300),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: _medications.isEmpty
                            ? const Center(
                                child: Text('Tanımlı ilaç yok', style: TextStyle(fontSize: 12, color: Colors.grey)))
                            : ListView.builder(
                                shrinkWrap: true,
                                itemCount: _medications.length,
                                itemBuilder: (ctx, index) {
                                  final med = _medications[index];
                                  return ListTile(
                                    dense: true,
                                    title: Text('${med.name} (${med.dosage})',
                                        style: const TextStyle(fontWeight: FontWeight.bold)),
                                    subtitle: Text('${med.timeSlot} - ${med.plannedTime}'),
                                    trailing: IconButton(
                                      icon: const Icon(Icons.delete, color: Colors.red, size: 20),
                                      onPressed: () async {
                                        try {
                                          // Deactivate rather than delete: deleting the row
                                          // would also delete its medication_logs history.
                                          await supabase
                                              .from('medications')
                                              .update({'is_active': false})
                                              .eq('id', med.id)
                                              .timeout(requestTimeout);
                                          if (mounted) {
                                            setState(() => _medications.removeWhere((m) => m.id == med.id));
                                          }
                                          if (dialogCtx.mounted) setDialogState(() {});
                                        } catch (error) {
                                          debugPrint('İlaç silinemedi: $error');
                                          if (dialogCtx.mounted) {
                                            ScaffoldMessenger.of(dialogCtx).showSnackBar(
                                              const SnackBar(
                                                content: Text('İlaç silinemedi. Lütfen tekrar deneyin.'),
                                              ),
                                            );
                                          }
                                        }
                                      },
                                    ),
                                  );
                                },
                              ),
                      ),
                      const Divider(height: 24),
                      const Text('Yeni İlaç Ekle:',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.primary)),
                      const SizedBox(height: 10),
                      TextField(
                        controller: nameController,
                        decoration: const InputDecoration(
                          labelText: 'İlaç Adı',
                          hintText: 'Örn: Coraspin',
                          border: OutlineInputBorder(),
                          contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: dosageController,
                              decoration: const InputDecoration(
                                labelText: 'Dozaj',
                                hintText: 'Örn: 100mg',
                                border: OutlineInputBorder(),
                                contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: timeController,
                              decoration: const InputDecoration(
                                labelText: 'Saat',
                                hintText: 'Örn: 09:00',
                                border: OutlineInputBorder(),
                                contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<String>(
                        initialValue: selectedTimeSlot,
                        decoration: const InputDecoration(
                          labelText: 'Öğün / Zaman',
                          border: OutlineInputBorder(),
                          contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        ),
                        items: timeSlots.map((slot) => DropdownMenuItem(value: slot, child: Text(slot))).toList(),
                        onChanged: (val) {
                          if (val != null) setDialogState(() => selectedTimeSlot = val);
                        },
                      ),
                      if (errorMessage != null) ...[
                        const SizedBox(height: 12),
                        Text(errorMessage!, style: const TextStyle(color: Colors.red)),
                      ],
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton(
                            onPressed: () => Navigator.pop(dialogCtx),
                            child: const Text('Kapat'),
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primary, foregroundColor: Colors.white),
                            onPressed: isSaving
                                ? null
                                : () async {
                                    final patientId = _patientId;
                                    final name = nameController.text.trim();
                                    final dosage = dosageController.text.trim().isEmpty
                                        ? '1 Doz'
                                        : dosageController.text.trim();
                                    final plannedTime = timeController.text.trim().isEmpty
                                        ? '09:00'
                                        : timeController.text.trim();
                                    if (patientId == null) return;
                                    if (name.isEmpty) {
                                      setDialogState(() => errorMessage = 'İlaç adı zorunludur.');
                                      return;
                                    }
                                    if (!RegExp(r'^([01]?\d|2[0-3]):[0-5]\d$').hasMatch(plannedTime)) {
                                      setDialogState(
                                        () => errorMessage = 'Saat 09:00 biçiminde olmalı.',
                                      );
                                      return;
                                    }
                                    setDialogState(() {
                                      isSaving = true;
                                      errorMessage = null;
                                    });
                                    try {
                                      await supabase.from('medications').insert({
                                        'patient_id': patientId,
                                        'name': name,
                                        'dosage': dosage,
                                        'time_slot': selectedTimeSlot,
                                        'scheduled_time': plannedTime,
                                        'created_by': supabase.auth.currentUser!.id,
                                      }).timeout(requestTimeout);
                                      nameController.clear();
                                      dosageController.clear();
                                      await _loadMedications();
                                    } catch (error) {
                                      errorMessage = saveErrorMessage(error);
                                    }
                                    isSaving = false;
                                    if (dialogCtx.mounted) setDialogState(() {});
                                  },
                            child: const Text('İlacı Kaydet'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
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
          onManageMedications: _showMedicationManagerDialog,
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
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => JournalScreen(selectedPatient: _patient),
                ),
              );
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
