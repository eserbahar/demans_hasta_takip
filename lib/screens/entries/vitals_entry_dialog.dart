import 'package:flutter/material.dart';

import '../../widgets/form_fields.dart';
import 'entry_dialog.dart';

/// Ateş/Nabız/Tansiyon (Vitals) entry dialog. Any of the measurements will do,
/// but at least one is required.
Future<void> showVitalsEntryDialog(
  BuildContext context, {
  required String patientId,
  required VoidCallback onSaved,
}) {
  const color = Color(0xFFC1483F);
  final tempController = TextEditingController();
  final pulseController = TextEditingController();
  final systolicController = TextEditingController();
  final diastolicController = TextEditingController();

  (Map<String, num?>, String?) parse() => parseVitals(
        temperature: tempController.text,
        pulse: pulseController.text,
        systolic: systolicController.text,
        diastolic: diastolicController.text,
      );

  return showEntryDialog(
    context,
    title: 'Ateş / Nabız / Tansiyon',
    icon: Icons.favorite,
    color: color,
    ratingLabel: 'Genel durum',
    onSaved: onSaved,
    validate: () => {'values': ?parse().$2},
    fields: (form) {
      final error = form.errorOf('values');
      void changed() => form.update(() {});
      final isEmpty = [tempController, pulseController, systolicController, diastolicController]
          .every((controller) => controller.text.trim().isEmpty);
      final markAll = error != null && isEmpty;
      return [
        LabeledField(
          label: 'En az bir ölçüm girin',
          isRequired: true,
          error: error,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: _numberField(tempController, 'Ateş', '36,5',
                        unit: '°C', decimal: true, hasError: markAll, onChanged: changed),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _numberField(pulseController, 'Nabız', '72',
                        hasError: markAll, onChanged: changed),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Text('Tansiyon (mmHg)'),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _numberField(systolicController, 'Büyük', '120',
                        hasError: markAll, onChanged: changed),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 10),
                    child: Text('/', style: TextStyle(fontSize: 24)),
                  ),
                  Expanded(
                    child: _numberField(diastolicController, 'Küçük', '80',
                        hasError: markAll, onChanged: changed),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              const Text("12'ye 8 ise 120 ve 80 yazın.", style: TextStyle(fontSize: 12)),
            ],
          ),
        ),
      ];
    },
    submit: (rating, notes) => insertEntry(
      'vitals_entries',
      patientId: patientId,
      rating: rating,
      notes: notes,
      values: parse().$1,
    ),
  );
}

/// Short label that never gets cut off on a phone.
Widget _numberField(
  TextEditingController controller,
  String label,
  String example, {
  required VoidCallback onChanged,
  String? unit,
  bool decimal = false,
  bool hasError = false,
}) {
  return TextField(
    controller: controller,
    keyboardType: TextInputType.numberWithOptions(decimal: decimal),
    onChanged: (_) => onChanged(),
    style: const TextStyle(fontSize: 18),
    decoration: InputDecoration(
      labelText: label,
      hintText: example,
      suffixText: unit,
      hintStyle: const TextStyle(color: Colors.black38),
      floatingLabelBehavior: FloatingLabelBehavior.always,
      border: const OutlineInputBorder(),
      enabledBorder: hasError
          ? const OutlineInputBorder(borderSide: BorderSide(color: requiredColor, width: 2))
          : null,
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
