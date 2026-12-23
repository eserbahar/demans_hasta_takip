import 'package:flutter/material.dart';

import '../../widgets/form_fields.dart';
import 'entry_dialog.dart';

/// İdrar Çıkışı (Urine) entry dialog.
Future<void> showUrineEntryDialog(
  BuildContext context, {
  required String patientId,
  required VoidCallback onSaved,
}) {
  const color = Color(0xFFB06A1E);
  const statuses = ['Normal', 'Az / Koyu', 'Bol / Berrak', 'Damla Damla', 'Sıkıştırma / Kaçırma'];
  final amountController = TextEditingController();
  String? status;

  return showEntryDialog(
    context,
    title: 'İdrar / Tuvalet Girişi',
    icon: Icons.wc,
    color: color,
    saveLabel: 'Ekle',
    onSaved: onSaved,
    validate: () => {
      'amount': ?AmountField.validate(amountController),
      if (status == null) 'status': 'İdrar durumunu seçin.',
    },
    fields: (form) => [
      AmountField(
        controller: amountController,
        error: form.errorOf('amount'),
        onChanged: () => form.update(() {}),
      ),
      ChoiceField<String>(
        label: 'İdrar durumu',
        isRequired: true,
        options: {for (final option in statuses) option: option},
        value: status,
        color: color,
        error: form.errorOf('status'),
        onChanged: (value) => form.update(() => status = value),
      ),
    ],
    submit: (rating, notes) => insertEntry(
      'urine_entries',
      patientId: patientId,
      rating: rating,
      notes: notes,
      values: {'amount_ml': AmountField.parse(amountController), 'status': status},
    ),
  );
}
