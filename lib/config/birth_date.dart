import 'package:flutter/services.dart';

/// Inserts the dots of GG.AA.YYYY while the user types digits.
class BirthDateFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    var digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    if (digits.length > 8) digits = digits.substring(0, 8);
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i == 2 || i == 4) buffer.write('.');
      buffer.write(digits[i]);
    }
    final text = buffer.toString();
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}

/// Parses GG.AA.YYYY. Returns `null` for impossible, future or pre-1900 dates.
DateTime? parseBirthDate(String text) {
  final match = RegExp(r'^(\d{2})\.(\d{2})\.(\d{4})$').firstMatch(text.trim());
  if (match == null) return null;
  final [day, month, year] = [for (var i = 1; i <= 3; i++) int.parse(match.group(i)!)];
  final date = DateTime(year, month, day);
  // DateTime turns 31.02 into 03.03 instead of rejecting it.
  if (date.day != day || date.month != month) return null;
  return year < 1900 || date.isAfter(DateTime.now()) ? null : date;
}

String formatBirthDate(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year}';

int ageOn(DateTime today, DateTime birthDate) {
  final hadBirthday = today.month > birthDate.month ||
      (today.month == birthDate.month && today.day >= birthDate.day);
  return today.year - birthDate.year - (hadBirthday ? 0 : 1);
}
