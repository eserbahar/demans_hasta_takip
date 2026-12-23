import 'package:flutter/material.dart';

import '../../config/request_helpers.dart';
import '../../main.dart' show supabase;
import '../../widgets/form_fields.dart';

/// What the fields of an entry dialog need from it.
class EntryFormState {
  /// Applies a change and rechecks the errors that are already showing.
  final void Function(VoidCallback change) update;
  final Map<String, String> _errors;

  const EntryFormState(this.update, this._errors);

  /// The error of a field, by the key [showEntryDialog]'s validate gave it.
  String? errorOf(String field) => _errors[field];
}

/// Dialog shared by all daily entries: the category's own [fields], then the
/// required stars, notes and the buttons. Nothing is chosen in advance, so an
/// entry never holds a value nobody observed. [submit] stores the entry.
Future<void> showEntryDialog(
  BuildContext context, {
  required String title,
  required IconData icon,
  required Color color,
  required Future<void> Function(int rating, String? notes) submit,
  VoidCallback? onSaved,
  List<Widget> Function(EntryFormState form)? fields,
  Map<String, String> Function()? validate,
  String ratingLabel = 'Nasıl geçti?',
  String saveLabel = 'Kaydet',
}) {
  return showDialog<void>(
    context: context,
    // A stray tap must not discard typed values or hide a failed save.
    barrierDismissible: false,
    builder: (_) => _EntryDialog(
      title: title,
      icon: icon,
      color: color,
      submit: submit,
      onSaved: onSaved,
      fields: fields,
      validate: validate,
      ratingLabel: ratingLabel,
      saveLabel: saveLabel,
    ),
  );
}

/// Adds a row to one of the entry tables.
Future<void> insertEntry(
  String table, {
  required String patientId,
  required int rating,
  required String? notes,
  Map<String, Object?> values = const {},
}) {
  return supabase.from(table).insert({
    'patient_id': patientId,
    'rating': rating,
    ...values,
    'notes': notes,
    'logged_by': supabase.auth.currentUser!.id,
  }).timeout(requestTimeout);
}

class _EntryDialog extends StatefulWidget {
  final String title;
  final IconData icon;
  final Color color;
  final Future<void> Function(int rating, String? notes) submit;
  final VoidCallback? onSaved;
  final List<Widget> Function(EntryFormState form)? fields;
  final Map<String, String> Function()? validate;
  final String ratingLabel;
  final String saveLabel;

  const _EntryDialog({
    required this.title,
    required this.icon,
    required this.color,
    required this.submit,
    required this.onSaved,
    required this.fields,
    required this.validate,
    required this.ratingLabel,
    required this.saveLabel,
  });

  @override
  State<_EntryDialog> createState() => _EntryDialogState();
}

class _EntryDialogState extends State<_EntryDialog> {
  static const _ratingKey = 'rating';

  final _notesController = TextEditingController();
  int? _rating;
  bool _showErrors = false;
  bool _isSaving = false;
  Map<String, String> _errors = const {};
  String? _saveError;

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  Map<String, String> _validate() => {
        ...?widget.validate?.call(),
        if (_rating == null) _ratingKey: 'Yıldız seçin.',
      };

  void _update(VoidCallback change) {
    setState(() {
      change();
      _saveError = null;
      if (_showErrors) _errors = _validate();
    });
  }

  Future<void> _save() async {
    final errors = _validate();
    setState(() {
      _showErrors = true;
      _errors = errors;
      _saveError = null;
      _isSaving = errors.isEmpty;
    });
    if (errors.isNotEmpty) return;
    final notes = _notesController.text.trim();
    try {
      await widget.submit(_rating!, notes.isEmpty ? null : notes);
    } catch (error) {
      debugPrint('Kayıt eklenemedi: $error');
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _saveError = saveErrorMessage(error);
      });
      return;
    }
    if (mounted) closeDialog(context);
    widget.onSaved?.call();
  }

  @override
  Widget build(BuildContext context) {
    final message = _saveError ??
        (_errors.isEmpty ? null : 'Kırmızıyla işaretli zorunlu alanları tamamlayın.');
    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      title: Row(
        children: [
          Icon(widget.icon, color: widget.color),
          const SizedBox(width: 8),
          Expanded(child: Text(widget.title, style: const TextStyle(fontSize: 18))),
        ],
      ),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const RequiredNote(),
                    const SizedBox(height: 16),
                    for (final field
                        in widget.fields?.call(EntryFormState(_update, _errors)) ?? const <Widget>[]) ...[
                      field,
                      const SizedBox(height: 20),
                    ],
                    RatingField(
                      label: widget.ratingLabel,
                      value: _rating,
                      color: widget.color,
                      error: _errors[_ratingKey],
                      onChanged: (value) => _update(() => _rating = value),
                    ),
                    const SizedBox(height: 20),
                    TextField(
                      controller: _notesController,
                      maxLines: 2,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        labelText: 'Notlar',
                        alignLabelWithHint: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // Outside the scroll area, so it is visible wherever the user is.
            if (message != null) FieldError(message),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.pop(context),
          child: const Text('İptal'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: widget.color,
            foregroundColor: Colors.white,
          ),
          onPressed: _isSaving ? null : _save,
          child: Text(widget.saveLabel),
        ),
      ],
    );
  }
}
