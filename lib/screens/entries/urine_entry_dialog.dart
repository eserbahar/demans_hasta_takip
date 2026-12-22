import 'package:flutter/material.dart';

import '../../config/request_helpers.dart';
import '../../main.dart' show supabase;
import '../../widgets/star_rating.dart';

/// İdrar Çıkışı (Urine) entry dialog — extends the pre-existing
/// amount/status flow with `StarRatingInput` + notes.
Future<void> showUrineEntryDialog(
  BuildContext context, {
  required String patientId,
  required VoidCallback onSaved,
}) async {
  const color = Colors.orange;
  String selectedStatus = 'Normal';
  final statusOptions = [
    'Normal',
    'Az / Koyu',
    'Bol / Berrak',
    'Damla Damla',
    'Sıkıştırma / Kaçırma',
  ];
  final amountController = TextEditingController();
  int rating = 3;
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
                Icon(Icons.wc, color: color),
                SizedBox(width: 8),
                Text('İdrar / Tuvalet Girişi', style: TextStyle(fontSize: 18)),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: const [
                      Text('Miktar (ml):',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.grey)),
                      Text(' *Zorunlu', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Colors.red)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: amountController,
                    keyboardType: TextInputType.number,
                    onChanged: (val) {
                      if (errorMessage != null && val.trim().isNotEmpty) {
                        setDialogState(() => errorMessage = null);
                      }
                    },
                    decoration: InputDecoration(
                      hintText: 'Örn: 150',
                      suffixText: 'ml',
                      errorText: errorMessage,
                      errorMaxLines: 4,
                      border: const OutlineInputBorder(),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [100, 150, 200, 250].map((ml) {
                      return ActionChip(
                        label: Text('$ml ml', style: const TextStyle(fontSize: 11)),
                        onPressed: () => setDialogState(() {
                          amountController.text = ml.toString();
                          errorMessage = null;
                        }),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
                  const Text('İdrar Tipi / Durumu:',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.grey)),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey.shade400),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: selectedStatus,
                        isExpanded: true,
                        items: statusOptions
                            .map((status) => DropdownMenuItem(value: status, child: Text(status)))
                            .toList(),
                        onChanged: (newValue) {
                          if (newValue != null) setDialogState(() => selectedStatus = newValue);
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text('Nasıl geçti?',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.grey)),
                  const SizedBox(height: 4),
                  StarRatingInput(
                    value: rating,
                    color: color,
                    onChanged: (value) => setDialogState(() => rating = value),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: notesController,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Notlar (opsiyonel)',
                      border: OutlineInputBorder(),
                    ),
                  ),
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
                        final amount = int.tryParse(amountController.text);
                        if (amount == null || amount <= 0 || amount > 10000) {
                          setDialogState(() => errorMessage = 'Lütfen 1-10000 ml arasında bir miktar girin');
                          return;
                        }
                        setDialogState(() {
                          isSaving = true;
                          errorMessage = null;
                        });
                        try {
                          await supabase.from('urine_entries').insert({
                            'patient_id': patientId,
                            'amount_ml': amount,
                            'status': selectedStatus,
                            'rating': rating,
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
                child: const Text('Ekle'),
              ),
            ],
          );
        },
      );
    },
  );
}
