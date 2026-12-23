import 'package:flutter/material.dart';

import '../../config/activity_categories.dart';
import '../../models/entries.dart';
import '../../widgets/form_fields.dart';
import 'entry_dialog.dart';

/// Shared dialog for Fiziksel / Zihinsel / Sosyal Aktivite — one
/// `activity_entries` row parameterized by [descriptor]'s
/// `activityDbCategory`.
Future<void> showActivityEntryDialog(
  BuildContext context, {
  required String patientId,
  required ActivityCategoryDescriptor descriptor,
  required VoidCallback onSaved,
}) {
  assert(descriptor.activityDbCategory != null);
  int? durationMinutes;

  return showEntryDialog(
    context,
    title: '${descriptor.label} Girişi',
    icon: descriptor.icon,
    color: descriptor.color,
    onSaved: onSaved,
    fields: (form) => [
      ChoiceField<int>(
        label: 'Süre',
        options: {for (final minutes in const [10, 20, 30, 60]) minutes: '$minutes dk'},
        value: durationMinutes,
        color: descriptor.color,
        onChanged: (value) => form.update(() => durationMinutes = value),
      ),
    ],
    submit: (rating, notes) => insertEntry(
      'activity_entries',
      patientId: patientId,
      rating: rating,
      notes: notes,
      values: {
        'category': descriptor.activityDbCategory!.dbValue,
        'duration_minutes': durationMinutes,
      },
    ),
  );
}
