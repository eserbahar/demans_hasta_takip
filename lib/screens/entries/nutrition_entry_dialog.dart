import 'package:flutter/material.dart';

import '../../widgets/form_fields.dart';
import 'entry_dialog.dart';

/// Beslenme (Nutrition) entry dialog.
Future<void> showNutritionEntryDialog(
  BuildContext context, {
  required String patientId,
  required VoidCallback onSaved,
}) {
  const color = Color(0xFFC97B4A);
  String? mealType;
  int? portionPercent;

  return showEntryDialog(
    context,
    title: 'Beslenme Girişi',
    icon: Icons.restaurant,
    color: color,
    onSaved: onSaved,
    validate: () => {if (mealType == null) 'meal': 'Öğün seçin.'},
    fields: (form) => [
      ChoiceField<String>(
        label: 'Öğün',
        isRequired: true,
        options: {for (final meal in const ['Kahvaltı', 'Öğle', 'Akşam', 'Ara Öğün']) meal: meal},
        value: mealType,
        color: color,
        error: form.errorOf('meal'),
        onChanged: (value) => form.update(() => mealType = value),
      ),
      ChoiceField<int>(
        label: 'Porsiyonun ne kadarı yendi?',
        options: {for (final percent in const [25, 50, 75, 100]) percent: '%$percent'},
        value: portionPercent,
        color: color,
        onChanged: (value) => form.update(() => portionPercent = value),
      ),
    ],
    submit: (rating, notes) => insertEntry(
      'nutrition_entries',
      patientId: patientId,
      rating: rating,
      notes: notes,
      values: {'meal_type': mealType, 'portion_percent': portionPercent},
    ),
  );
}
