import 'package:flutter/material.dart';

import '../config/app_colors.dart';

/// Reminder that the app only keeps records (App Store guideline 1.4.1).
class MedicalNotice extends StatelessWidget {
  const MedicalNotice({super.key});

  @override
  Widget build(BuildContext context) {
    return const SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(24, 8, 24, 12),
        child: Text(
          'Bu uygulama yalnızca kayıt tutar, tıbbi tavsiye vermez. '
          'Tedaviyle ilgili kararlardan önce doktorunuza danışın.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: AppColors.bodyText),
        ),
      ),
    );
  }
}
