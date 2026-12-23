import 'package:flutter/material.dart';

import '../../widgets/form_fields.dart';
import 'entry_dialog.dart';

/// Sıvı Alımı (Fluid) entry dialog.
Future<void> showFluidEntryDialog(
  BuildContext context, {
  required String patientId,
  required VoidCallback onSaved,
}) {
  const color = Color(0xFF3E7CB1);
  const drinks = ['Su', 'Çay', 'Meyve Suyu', 'Ayran', 'Çorba', 'Süt', 'Diğer'];
  final amountController = TextEditingController();
  String? drink;

  return showEntryDialog(
    context,
    title: 'Sıvı Girişi Yap',
    icon: Icons.local_drink,
    color: color,
    saveLabel: 'Ekle',
    onSaved: onSaved,
    validate: () => {
      if (drink == null) 'drink': 'İçecek türünü seçin.',
      'amount': ?AmountField.validate(amountController),
    },
    fields: (form) => [
      ChoiceField<String>(
        label: 'İçecek türü',
        isRequired: true,
        options: {for (final option in drinks) option: option},
        value: drink,
        color: color,
        error: form.errorOf('drink'),
        onChanged: (value) => form.update(() => drink = value),
      ),
      AmountField(
        controller: amountController,
        error: form.errorOf('amount'),
        onChanged: () => form.update(() {}),
      ),
    ],
    submit: (rating, notes) => insertEntry(
      'fluid_entries',
      patientId: patientId,
      rating: rating,
      notes: notes,
      values: {'amount_ml': AmountField.parse(amountController), 'type': drink},
    ),
  );
}
