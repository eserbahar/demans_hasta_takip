import 'package:flutter/material.dart';

import '../../config/drinks.dart';
import '../../widgets/form_fields.dart';
import 'entry_dialog.dart';

/// Sıvı Alımı (Fluid) entry dialog.
Future<void> showFluidEntryDialog(
  BuildContext context, {
  required String patientId,
  required VoidCallback onSaved,
}) {
  const color = Color(0xFF3E7CB1);
  String? drink;
  double? count;

  return showEntryDialog(
    context,
    title: 'Sıvı Girişi Yap',
    icon: Icons.local_drink,
    color: color,
    saveLabel: 'Ekle',
    onSaved: onSaved,
    validate: () => {
      if (drink == null) 'drink': 'İçecek türünü seçin.',
      if (count == null) 'count': 'Miktarı seçin.',
    },
    fields: (form) {
      final vessel = drinks[drink];
      return [
        ChoiceField<String>(
          label: 'İçecek türü',
          isRequired: true,
          options: {for (final option in drinks.keys) option: option},
          value: drink,
          color: color,
          error: form.errorOf('drink'),
          onChanged: (value) => form.update(() => drink = value),
        ),
        ChoiceField<double>(
          label: 'Kaç ${vessel?.name ?? 'bardak'}?',
          isRequired: true,
          options: vesselCounts,
          value: count,
          color: color,
          helper: vessel == null
              ? null
              : count == null
                  ? '1 ${vessel.name} yaklaşık ${vessel.ml} ml.'
                  : 'Yaklaşık ${vesselMl(drink!, count!)} ml olarak kaydedilir.',
          error: form.errorOf('count'),
          onChanged: (value) => form.update(() => count = value),
        ),
      ];
    },
    submit: (rating, notes) => insertEntry(
      'fluid_entries',
      patientId: patientId,
      rating: rating,
      notes: notes,
      values: {'amount_ml': vesselMl(drink!, count!), 'type': drink},
    ),
  );
}
