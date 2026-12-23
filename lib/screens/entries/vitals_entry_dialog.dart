import 'package:flutter/material.dart';

import '../../config/request_helpers.dart';
import '../../main.dart' show supabase;
import '../../widgets/star_rating.dart';

/// Ateş/Nabız/Tansiyon (Vitals) entry dialog.
/// Fields: star rating (same treatment as every other category) + four
/// optional numeric fields (°C, bpm, sistolik, diyastolik) + notes; at
/// least one numeric field must be filled before save.
/// *(exact UI TBD from user per the implementation plan — placeholder.)*
Future<void> showVitalsEntryDialog(
  BuildContext context, {
  required String patientId,
  required VoidCallback onSaved,
}) async {
  const color = Color(0xFFC1483F);
  int rating = 3;
  final tempController = TextEditingController();
  final pulseController = TextEditingController();
  final systolicController = TextEditingController();
  final diastolicController = TextEditingController();
  final notesController = TextEditingController();
  String? errorMessage;
  bool isSaving = false;

  await showDialog(
    context: context,
    // A stray tap must not discard typed values or hide a failed save.
    barrierDismissible: false,
    builder: (dialogCtx) {
      return StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            title: const Row(
              children: [
                Icon(Icons.favorite, color: color),
                SizedBox(width: 8),
                Text('Ateş / Nabız / Tansiyon', style: TextStyle(fontSize: 18)),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Genel durum:',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.grey)),
                  const SizedBox(height: 4),
                  StarRatingInput(
                    value: rating,
                    color: color,
                    onChanged: (value) => setDialogState(() => rating = value),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: tempController,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(
                            labelText: 'Ateş',
                            suffixText: '°C',
                            border: OutlineInputBorder(),
                            contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: pulseController,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Nabız',
                            suffixText: 'bpm',
                            border: OutlineInputBorder(),
                            contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  const Text('Tansiyon (mmHg)', style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(child: _pressureField(systolicController, 'Büyük', '120')),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 10),
                        child: Text('/', style: TextStyle(fontSize: 24)),
                      ),
                      Expanded(child: _pressureField(diastolicController, 'Küçük', '80')),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    "12'ye 8 ise 120 ve 80 yazın.",
                    style: TextStyle(fontSize: 12),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: notesController,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Notlar (opsiyonel)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  if (errorMessage != null) ...[
                    const SizedBox(height: 12),
                    Text(errorMessage!, style: const TextStyle(color: Colors.red)),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: isSaving ? null : () => Navigator.pop(dialogCtx),
                child: const Text('İptal'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: color, foregroundColor: Colors.white),
                onPressed: isSaving
                    ? null
                    : () async {
                        final (values, validationError) = parseVitals(
                          temperature: tempController.text,
                          pulse: pulseController.text,
                          systolic: systolicController.text,
                          diastolic: diastolicController.text,
                        );
                        if (validationError != null) {
                          setDialogState(() => errorMessage = validationError);
                          return;
                        }

                        setDialogState(() {
                          isSaving = true;
                          errorMessage = null;
                        });
                        try {
                          await supabase.from('vitals_entries').insert({
                            'patient_id': patientId,
                            'rating': rating,
                            ...values,
                            'notes': notesController.text.trim().isEmpty
                                ? null
                                : notesController.text.trim(),
                            'logged_by': supabase.auth.currentUser!.id,
                          }).timeout(requestTimeout);
                          closeDialog(dialogCtx);
                          onSaved();
                        } catch (error) {
                          if (!dialogCtx.mounted) return;
                          setDialogState(() {
                            isSaving = false;
                            errorMessage = saveErrorMessage(error);
                          });
                        }
                      },
                child: const Text('Kaydet'),
              ),
            ],
          );
        },
      );
    },
  );
}

/// Short label that never gets cut off on a phone; the heading above both
/// fields says what they are.
Widget _pressureField(TextEditingController controller, String label, String example) {
  return TextField(
    controller: controller,
    keyboardType: TextInputType.number,
    style: const TextStyle(fontSize: 18),
    decoration: InputDecoration(
      labelText: label,
      hintText: example,
      hintStyle: const TextStyle(color: Colors.black38),
      floatingLabelBehavior: FloatingLabelBehavior.always,
      border: const OutlineInputBorder(),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
    ),
  );
}

/// Validates the four vitals fields. Every filled-in field must be a number in
/// the range the database accepts, so a typo is reported instead of silently
/// dropped. Returns the column values, or an error message to show.
(Map<String, num?>, String?) parseVitals({
  required String temperature,
  required String pulse,
  required String systolic,
  required String diastolic,
}) {
  final fields = [
    ('temperature_c', 'Ateş', temperature, 30, 45, true),
    ('pulse_bpm', 'Nabız', pulse, 20, 250, false),
    ('bp_systolic', 'Büyük tansiyon', systolic, 50, 260, false),
    ('bp_diastolic', 'Küçük tansiyon', diastolic, 30, 200, false),
  ];
  final values = <String, num?>{};
  for (final (column, label, rawText, min, max, allowDecimal) in fields) {
    final text = rawText.trim().replaceAll(',', '.');
    if (text.isEmpty) {
      values[column] = null;
      continue;
    }
    final value = allowDecimal ? double.tryParse(text) : int.tryParse(text);
    if (value == null || !(value >= min && value <= max)) {
      return (const {}, '$label $min-$max arasında bir sayı olmalı.');
    }
    values[column] = value;
  }
  if (values.values.every((value) => value == null)) {
    return (const {}, 'En az bir ölçüm (ateş, nabız veya tansiyon) girin.');
  }
  if ((values['bp_systolic'] == null) != (values['bp_diastolic'] == null)) {
    return (const {}, 'Tansiyon için büyük ve küçük değeri birlikte girin.');
  }
  if (values case {'bp_systolic': final num high, 'bp_diastolic': final num low} when high <= low) {
    return (const {}, 'Büyük tansiyon küçükten yüksek olmalı. Değerler yer değiştirmiş olabilir.');
  }
  return (values, null);
}
