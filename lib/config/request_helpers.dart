import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Upper bound for a single load or save, so a dead connection ends in an
/// error message instead of an endless spinner.
const requestTimeout = Duration(seconds: 15);

/// User-facing Turkish message for a failed save.
String saveErrorMessage(Object error) {
  if (error is TimeoutException) {
    return 'Sunucu yanıt vermedi. Tekrar kaydetmeden önce kaydın eklenip eklenmediğini kontrol edin.';
  }
  if (error is PostgrestException) {
    return switch (error.code) {
      '23514' => 'Girilen değer izin verilen aralığın dışında.',
      '42501' => 'Bu hasta için kayıt yapma yetkiniz yok.',
      _ => 'Kaydedilemedi: ${error.message}',
    };
  }
  return 'Kaydedilemedi. İnternet bağlantınızı kontrol edip tekrar deneyin.';
}

/// Closes the dialog only if it is still the top route. A dialog the user
/// already dismissed stays mounted during its exit animation, and popping then
/// would close the screen underneath.
void closeDialog(BuildContext dialogContext) {
  if (!dialogContext.mounted) return;
  if (ModalRoute.of(dialogContext)?.isCurrent ?? false) Navigator.pop(dialogContext);
}
