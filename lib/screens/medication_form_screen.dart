import 'package:flutter/material.dart';

import '../config/request_helpers.dart';
import '../main.dart' show supabase;
import '../models/medication.dart';

const commonTimes = ['08:00', '12:00', '18:00', '22:00'];

/// Adds a medication at one or more times a day; each time becomes its own
/// row, given and logged separately. Pops with `true` once saved.
class MedicationFormScreen extends StatefulWidget {
  final String patientId;
  final List<Medication> existing;

  const MedicationFormScreen({super.key, required this.patientId, required this.existing});

  @override
  State<MedicationFormScreen> createState() => _MedicationFormScreenState();
}

class _MedicationFormScreenState extends State<MedicationFormScreen> {
  final _nameController = TextEditingController();
  final _dosageController = TextEditingController();
  final _times = <String>{};
  bool _isSaving = false;
  String? _errorMessage;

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
      _errorMessage = null;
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
        if (medication.groupKey == key && _times.contains(medication.plannedTime))
          medication.plannedTime,
    ];
    final validationError = name.isEmpty
        ? 'İlaç adını girin.'
        : times.isEmpty
            ? 'En az bir saat seçin.'
            : duplicates.isNotEmpty
                ? 'Bu ilaç ${duplicates.join(', ')} için zaten ekli.'
                : null;
    if (validationError != null) {
      setState(() => _errorMessage = validationError);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });
    try {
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
      appBar: AppBar(title: const Text('İlaç Ekle')),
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
                      _field(_nameController, 'İlaç adı', 'Örn: Coraspin'),
                      const SizedBox(height: 12),
                      _field(_dosageController, 'Doz', 'Örn: 100 mg veya 1 tablet'),
                      const SizedBox(height: 20),
                      Text(
                        'Hangi saatlerde verilecek?',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      const Text('Birden fazla saat seçebilirsiniz.'),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          for (final time in times)
                            FilterChip(
                              label: Text(time),
                              selected: _times.contains(time),
                              onSelected: _isSaving
                                  ? null
                                  : (selected) => setState(() {
                                        selected ? _times.add(time) : _times.remove(time);
                                        _errorMessage = null;
                                      }),
                            ),
                          ActionChip(
                            avatar: const Icon(Icons.add, size: 18),
                            label: const Text('Başka saat'),
                            onPressed: _isSaving ? null : _pickTime,
                          ),
                        ],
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
                    : const Text('İlacı Kaydet'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _field(TextEditingController controller, String label, String hint) {
    return TextField(
      controller: controller,
      enabled: !_isSaving,
      textCapitalization: TextCapitalization.sentences,
      textInputAction: TextInputAction.next,
      onChanged: (_) {
        if (_errorMessage != null) setState(() => _errorMessage = null);
      },
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        border: const OutlineInputBorder(),
      ),
    );
  }
}
