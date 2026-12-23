import 'package:flutter/material.dart';

import '../../widgets/form_fields.dart';
import 'entry_dialog.dart';

/// Dışkılama (Bowel) entry dialog.
Future<void> showBowelEntryDialog(
  BuildContext context, {
  required String patientId,
  required VoidCallback onSaved,
}) {
  const color = Color(0xFF8B6449);
  String? consistency;

  return showEntryDialog(
    context,
    title: 'Dışkılama Girişi',
    icon: Icons.hourglass_bottom,
    color: color,
    onSaved: onSaved,
    validate: () => {if (consistency == null) 'consistency': 'Kıvam seçin.'},
    fields: (form) => [
      ChoiceField<String>(
        label: 'Kıvam',
        isRequired: true,
        options: {for (final option in const ['Sert', 'Normal', 'Yumuşak', 'Sulu']) option: option},
        value: consistency,
        color: color,
        error: form.errorOf('consistency'),
        onChanged: (value) => form.update(() => consistency = value),
      ),
    ],
    submit: (rating, notes) => insertEntry(
      'bowel_entries',
      patientId: patientId,
      rating: rating,
      notes: notes,
      values: {'consistency': consistency},
    ),
  );
}
