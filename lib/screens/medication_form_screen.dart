import 'package:flutter/material.dart';

import '../config/app_colors.dart';
import '../config/request_helpers.dart';
import '../main.dart' show supabase;
import '../models/medication.dart';
import '../widgets/form_fields.dart';

const commonTimes = ['08:00', '12:00', '18:00', '22:00'];

/// Adds or edits a medication with one or more times a day; each time is its
/// own row, given and logged separately. Doses already given keep the name and
/// dose they were recorded with. Pops with `true` once saved.
class MedicationFormScreen extends StatefulWidget {
  final String patientId;
  final List<Medication> existing;

  /// All daily doses of the medicine to edit; empty to add a new one.
  final List<Medication> editing;

  const MedicationFormScreen({
    super.key,
    required this.patientId,
    required this.existing,
    this.editing = const [],
  });

  @override
  State<MedicationFormScreen> createState() => _MedicationFormScreenState();
}

class _MedicationFormScreenState extends State<MedicationFormScreen> {
  late final _nameController = TextEditingController(text: _isEditing ? _editing.first.name : '');
  late final _dosageController =
      TextEditingController(text: _isEditing ? _editing.first.dosage : '');
  late final _times = {for (final dose in _editing) dose.plannedTime};
  late String? _mealTiming = _isEditing ? _editing.first.mealTiming : null;
  bool _isSaving = false;
  String? _nameError;
  String? _timesError;
  String? _errorMessage;

  List<Medication> get _editing => widget.editing;
  bool get _isEditing => _editing.isNotEmpty;

  @override
  void dispose() {
    _nameController.dispose();
    _dosageController.dispose();
    super.dispose();
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 9, minute: 0),
      helpText: 'Saat seçin',
      cancelText: 'İptal',
      confirmText: 'Tamam',
      hourLabelText: 'Saat',
      minuteLabelText: 'Dakika',
      errorInvalidText: 'Geçerli bir saat girin',
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _times.add(
        '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}',
      );
      _timesError = null;
    });
  }

  Future<void> _save() async {
    final name = _nameController.text.trim();
    final dosage =
        _dosageController.text.trim().isEmpty ? '1 doz' : _dosageController.text.trim();
    final times = _times.toList()..sort();
    final key = Medication.keyFor(name, dosage);
    final duplicates = [
      for (final medication in widget.existing)
        if (!_editing.contains(medication) &&
            medication.groupKey == key &&
            _times.contains(medication.plannedTime))
          medication.plannedTime,
    ];
    setState(() {
      _errorMessage = null;
      _nameError = name.isEmpty ? 'İlaç adını girin.' : null;
      _timesError = times.isEmpty
          ? 'En az bir saat seçin.'
          : duplicates.isNotEmpty
              ? 'Bu ilaç ${duplicates.join(', ')} için zaten ekli.'
              : null;
    });
    if (_nameError != null || _timesError != null) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });
    try {
      if (_isEditing) {
        await supabase.rpc('update_medication', params: {
          'p_ids': [for (final dose in _editing) dose.id],
          'p_name': name,
          'p_dosage': dosage,
          'p_times': times,
          'p_meal_timing': _mealTiming,
        }).timeout(requestTimeout);
        if (mounted) Navigator.of(context).pop(true);
        return;
      }
      final userId = supabase.auth.currentUser!.id;
      await supabase.from('medications').insert([
        for (final time in times)
          {
            'patient_id': widget.patientId,
            'name': name,
            'dosage': dosage,
            // Required column from before the exact time replaced it.
            'time_slot': timeSlotFor(time),
            'scheduled_time': time,
            'meal_timing': _mealTiming,
            'created_by': userId,
          },
      ]).timeout(requestTimeout);
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      debugPrint('İlaç kaydedilemedi: $error');
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _errorMessage = saveErrorMessage(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final times = {...commonTimes, ..._times}.toList()..sort();
    return Scaffold(
      appBar: AppBar(title: Text(_isEditing ? 'İlacı Düzenle' : 'İlaç Ekle')),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              Card(
                color: Colors.white,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const RequiredNote(),
                      const SizedBox(height: 16),
                      _field(
                        _nameController,
                        'İlaç adı',
                        'Örn: Coraspin',
                        isRequired: true,
                        error: _nameError,
                      ),
                      const SizedBox(height: 16),
                      _field(
                        _dosageController,
                        'Doz',
                        'Örn: 100 mg veya 1 tablet',
                        helper: 'Boş bırakırsanız "1 doz" yazılır.',
                      ),
                      const SizedBox(height: 20),
                      ChoiceField<String>(
                        label: 'Aç mı, tok mu alınacak?',
                        options: mealTimingLabels,
                        value: _mealTiming,
                        color: AppColors.primary,
                        onChanged: (value) {
                          if (!_isSaving) setState(() => _mealTiming = value);
                        },
                      ),
                      const SizedBox(height: 20),
                      LabeledField(
                        label: 'Hangi saatlerde verilecek?',
                        isRequired: true,
                        error: _timesError,
                        child: Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          for (final time in times)
                            FilterChip(
                              label: Text(time),
                              side: _timesError == null
                                  ? null
                                  : const BorderSide(color: requiredColor),
                              selected: _times.contains(time),
                              onSelected: _isSaving
                                  ? null
                                  : (selected) => setState(() {
                                        selected ? _times.add(time) : _times.remove(time);
                                        _timesError = null;
                                      }),
                            ),
                          ActionChip(
                            avatar: const Icon(Icons.add, size: 18),
                            label: const Text('Başka saat'),
                            onPressed: _isSaving ? null : _pickTime,
                          ),
                        ],
                      ),
                      ),
                    ],
                  ),
                ),
              ),
              if (_errorMessage != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(_errorMessage!, style: const TextStyle(color: Colors.red)),
                ),
              if (_isEditing)
                const Padding(
                  padding: EdgeInsets.only(top: 12),
                  child: Text(
                    'Değişiklik bundan sonraki dozlar için geçerlidir. '
                    'Daha önce verilen dozlar, verildikleri andaki ad ve dozla kayıtlı kalır.',
                  ),
                ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _isSaving ? null : _save,
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                child: _isSaving
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(_isEditing ? 'Değişiklikleri Kaydet' : 'İlacı Kaydet'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _field(
    TextEditingController controller,
    String label,
    String hint, {
    bool isRequired = false,
    String? helper,
    String? error,
  }) {
    return TextField(
      controller: controller,
      enabled: !_isSaving,
      textCapitalization: TextCapitalization.sentences,
      textInputAction: TextInputAction.next,
      onChanged: (_) {
        if (error != null) setState(() => _nameError = null);
      },
      decoration: InputDecoration(
        label: FieldLabel(label, isRequired: isRequired),
        hintText: hint,
        helperText: helper,
        errorText: error,
        border: const OutlineInputBorder(),
      ),
    );
  }
}
