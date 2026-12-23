import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'star_rating.dart';

const requiredColor = Color(0xFFB3261E);

/// [text] followed by a red star when the field must be filled in.
class FieldLabel extends StatelessWidget {
  final String text;
  final bool isRequired;
  final TextStyle? style;

  const FieldLabel(this.text, {super.key, this.isRequired = false, this.style});

  @override
  Widget build(BuildContext context) => Text.rich(
        TextSpan(
          text: text,
          children: [
            if (isRequired) const TextSpan(text: ' *', style: TextStyle(color: requiredColor)),
          ],
        ),
        style: style,
        semanticsLabel: isRequired ? '$text, zorunlu' : null,
      );
}

/// Explains the star; goes above the first field of a form.
class RequiredNote extends StatelessWidget {
  const RequiredNote({super.key});

  @override
  Widget build(BuildContext context) => const Text.rich(
        TextSpan(
          text: '*',
          style: TextStyle(color: requiredColor, fontWeight: FontWeight.bold),
          children: [
            TextSpan(
              text: ' işaretli alanlar zorunludur.',
              style: TextStyle(color: Color(0xFF5F5A52), fontWeight: FontWeight.normal),
            ),
          ],
        ),
        style: TextStyle(fontSize: 12),
      );
}

/// A bold label, the field itself and, in red, what is wrong with it.
class LabeledField extends StatelessWidget {
  final String label;
  final bool isRequired;
  final String? error;
  final Widget child;

  const LabeledField({
    super.key,
    required this.label,
    required this.child,
    this.isRequired = false,
    this.error,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FieldLabel(
          label,
          isRequired: isRequired,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        child,
        if (error != null) FieldError(error!),
      ],
    );
  }
}

class FieldError extends StatelessWidget {
  final String message;

  const FieldError(this.message, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Row(
          children: [
            const Icon(Icons.error_outline, size: 16, color: requiredColor),
            const SizedBox(width: 6),
            Expanded(
              child: Text(message, style: const TextStyle(fontSize: 13, color: requiredColor)),
            ),
          ],
        ),
      );
}

/// One choice out of a few, all visible. An optional choice can be cleared by
/// tapping it again.
class ChoiceField<T> extends StatelessWidget {
  final String label;
  final Map<T, String> options;
  final T? value;
  final ValueChanged<T?> onChanged;
  final Color color;
  final bool isRequired;
  final String? error;

  const ChoiceField({
    super.key,
    required this.label,
    required this.options,
    required this.value,
    required this.onChanged,
    required this.color,
    this.isRequired = false,
    this.error,
  });

  @override
  Widget build(BuildContext context) {
    return LabeledField(
      label: label,
      isRequired: isRequired,
      error: error,
      child: Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          for (final MapEntry(key: option, value: text) in options.entries)
            ChoiceChip(
              label: Text(text),
              selected: value == option,
              selectedColor: color.withValues(alpha: 0.2),
              side: error == null ? null : const BorderSide(color: requiredColor),
              onSelected: (selected) {
                if (selected) {
                  onChanged(option);
                } else if (!isRequired) {
                  onChanged(null);
                }
              },
            ),
        ],
      ),
    );
  }
}

/// Required amount in ml, typed or picked.
class AmountField extends StatelessWidget {
  final TextEditingController controller;
  final VoidCallback onChanged;
  final String? error;

  const AmountField({super.key, required this.controller, required this.onChanged, this.error});

  static int? parse(TextEditingController controller) => int.tryParse(controller.text.trim());

  /// What is wrong with the amount, or null when it is fine.
  static String? validate(TextEditingController controller) {
    if (controller.text.trim().isEmpty) return 'Miktarı girin veya seçin.';
    final amount = parse(controller);
    return amount == null || amount <= 0 || amount > 10000
        ? '1 ile 10.000 ml arasında bir miktar girin.'
        : null;
  }

  @override
  Widget build(BuildContext context) {
    return LabeledField(
      label: 'Miktar',
      isRequired: true,
      error: error,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: controller,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            onChanged: (_) => onChanged(),
            decoration: InputDecoration(
              hintText: 'Örn: 150',
              suffixText: 'ml',
              border: const OutlineInputBorder(),
              enabledBorder: error == null
                  ? null
                  : const OutlineInputBorder(borderSide: BorderSide(color: requiredColor, width: 2)),
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final ml in const [100, 150, 200, 250])
                ActionChip(
                  label: Text('$ml ml'),
                  onPressed: () {
                    controller.text = '$ml';
                    onChanged();
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Required star rating that says what the stars mean.
class RatingField extends StatelessWidget {
  final String label;
  final int? value;
  final ValueChanged<int> onChanged;
  final Color color;
  final String? error;

  const RatingField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    required this.color,
    this.error,
  });

  static const _meanings = ['Çok kötü', 'Kötü', 'Orta', 'İyi', 'Çok iyi'];

  @override
  Widget build(BuildContext context) {
    final rating = value;
    return LabeledField(
      label: label,
      isRequired: true,
      error: error,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          StarRatingInput(
            value: rating ?? 0,
            color: error == null ? color : requiredColor,
            onChanged: onChanged,
          ),
          const SizedBox(height: 2),
          Text(
            rating == null ? '1: çok kötü, 5: çok iyi' : _meanings[rating - 1],
            style: const TextStyle(fontSize: 12),
          ),
        ],
      ),
    );
  }
}
