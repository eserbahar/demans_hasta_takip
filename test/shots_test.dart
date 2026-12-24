import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:demans_1/config/app_colors.dart';
import 'package:demans_1/screens/entries/vitals_entry_dialog.dart';
import 'package:demans_1/screens/entries/fluid_entry_dialog.dart';
import 'package:demans_1/screens/medication_form_screen.dart';
import 'package:demans_1/screens/patient_form_screen.dart';
import 'package:demans_1/screens/sign_up_screen.dart';
import 'package:demans_1/models/medication.dart';
import 'package:demans_1/models/overview.dart';
import 'package:demans_1/services/overview_pdf.dart';
import 'package:demans_1/screens/journal_screen.dart';
import 'package:demans_1/screens/log_today_screen.dart';
import 'package:demans_1/screens/medication_manager_screen.dart';
import 'package:demans_1/models/patient.dart';
// ignore: depend_on_referenced_packages
import 'package:google_fonts/google_fonts.dart';
import 'package:demans_1/widgets/trend_chart.dart';
// ignore: depend_on_referenced_packages
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';


import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';


class Fake extends http.BaseClient {
  static List<Map<String, dynamic>> rows(String t, DateTime from) {
    final n = DateTime.now();
    final out = <Map<String, dynamic>>[];
    for (var d = 89; d >= 0; d--) {
      final k = (d * 7919 + 3) % 13;
      if (d == 4 || d == 40) continue;
      void add(int h, int m, int rating, Map<String, dynamic> v) {
        final at = DateTime(n.year, n.month, n.day - d, h, m);
        if (!at.isBefore(from) && at.isBefore(n)) out.add({'id': '$t$d$h', 'logged_at': at.toUtc().toIso8601String(), 'rating': rating, 'notes': null, 'status': 'Normal', ...v});
      }
      final r = 3 + k % 3;
      switch (t) {
        case 'medication_logs':
          add(8, 5, 5, {'medication_id': 'a', 'status': 'taken', 'medication_name': 'Metformin', 'dosage': '500 mg'});
          add(9, 10, 5, {'medication_id': 'b', 'status': 'taken', 'medication_name': 'Amlodipin', 'dosage': '5 mg'});
          if (d > 0 && k % 5 != 0) add(18, 20, 4, {'medication_id': 'c', 'status': 'taken', 'medication_name': 'Metformin', 'dosage': '500 mg'});
        case 'fluid_entries':
          add(8, 30, 4, {'amount_ml': 200, 'type': 'Çay'}); add(11, 0, 4, {'amount_ml': 200 + k % 3 * 100, 'type': 'Su'});
          add(13, 0, 4, {'amount_ml': 250, 'type': 'Çorba'}); add(16, 15, r, {'amount_ml': 200 + k % 2 * 200, 'type': 'Su'});
        case 'urine_entries': for (final h in [7, 12, 16]) { add(h, 40, 4, {}); } if (k.isEven) add(20, 0, 4, {});
        case 'bowel_entries': if (d == 0 || k % 3 != 0) add(9, 40, 4, {'consistency': 'Normal'});
        case 'nutrition_entries': add(8, 20, 4, {'meal_type': 'Kahvaltı', 'portion_percent': 75}); add(12, 50, r, {'meal_type': 'Öğle', 'portion_percent': k.isEven ? 100 : 50}); add(19, 0, 4, {'meal_type': 'Akşam', 'portion_percent': 75});
        case 'vitals_entries': add(9, 0, 4, {'temperature_c': 36.3 + k % 5 / 10, 'pulse_bpm': 68 + k, 'bp_systolic': 122 + k, 'bp_diastolic': 76 + k % 7});
        case 'activity_entries': add(10, 30, r, {'category': 'physical', 'duration_minutes': 20 + k % 3 * 10}); add(15, 0, 4, {'category': 'mental', 'duration_minutes': 30}); if (d == 0 || k.isOdd) add(17, 0, 5, {'category': 'social', 'duration_minutes': 60});
      }
    }
    return out;
  }
  @override
  Future<http.StreamedResponse> send(http.BaseRequest r) async {
    final t = r.url.pathSegments.last;
    final f = r.url.queryParametersAll['logged_at'];
    var out = t == 'medications'
        ? <Map<String, dynamic>>[for (final (id, name, dose, time, meal) in [('a', 'Metformin', '500 mg', '08:00', 'tok'), ('b', 'Amlodipin', '5 mg', '09:00', 'tok'), ('c', 'Metformin', '500 mg', '18:00', 'tok'), ('d', 'Donepezil', '10 mg', '22:00', null)]) {'id': id, 'name': name, 'dosage': dose, 'scheduled_time': '$time:00', 'meal_timing': meal}]
        : rows(t, f == null ? DateTime(2000) : DateTime.parse(f.first.substring(4)).toLocal());
    if (f != null && f.length > 1 && f[1].startsWith('lt.')) { final u = DateTime.parse(f[1].substring(3)); out = out.where((x) => DateTime.parse(x['logged_at']).isBefore(u)).toList(); }
    if ((r.url.queryParameters['order'] ?? '').contains('.desc')) out = out.reversed.toList();
    return http.StreamedResponse(Stream.value(utf8.encode(jsonEncode(out))), 200, request: r, headers: {'content-type': 'application/json; charset=utf-8'});
  }
}

final patient = RemotePatient(id: 'p', fullName: 'Fatma Yılmaz', birthDate: DateTime(1948, 5, 14), bloodType: bloodTypes.first, medicalConditions: const ['Alzheimer', 'Hipertansiyon', 'Diyabet'], notes: 'Sabahları kahvaltıdan önce kısa yürüyüş yapmayı seviyor.');

ThemeData theme() {
  final textTheme = GoogleFonts.figtreeTextTheme();
  final displayFont = GoogleFonts.frauncesTextTheme();
  return ThemeData(platform: TargetPlatform.iOS, scaffoldBackgroundColor: AppColors.background,
    colorScheme: ColorScheme.fromSeed(seedColor: AppColors.primary, primary: AppColors.primary, surface: Colors.white),
    appBarTheme: AppBarTheme(backgroundColor: AppColors.background, foregroundColor: AppColors.bodyText, elevation: 0,
      titleTextStyle: textTheme.titleLarge?.copyWith(fontSize: 19, fontWeight: FontWeight.bold, color: AppColors.bodyText)),
    textTheme: textTheme.copyWith(titleLarge: displayFont.titleLarge, titleMedium: displayFont.titleMedium, headlineSmall: displayFont.headlineSmall, headlineMedium: displayFont.headlineMedium),
    dialogTheme: const DialogThemeData(backgroundColor: Colors.white), useMaterial3: true);
}

void main() {
  setUpAll(() async { SharedPreferences.setMockInitialValues({}); await Supabase.initialize(url: 'https://t.supabase.co', publishableKey: 't', httpClient: Fake(), authOptions: const FlutterAuthClientOptions(localStorage: EmptyLocalStorage(), detectSessionInUri: false, autoRefreshToken: false)); });
  testWidgets('shots', (tester) async {
    debugDisableShadows = false;
    late ThemeData appTheme;
    await tester.runAsync(() async {
      HttpOverrides.global = null;
      appTheme = theme();
      await GoogleFonts.pendingFonts();
      final dir = '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
      for (final (family, file) in [('Roboto', 'Roboto-Regular.ttf'), ('Roboto', 'Roboto-Bold.ttf'), ('MaterialIcons', 'MaterialIcons-Regular.otf')]) {
        final data = File('$dir/$file').readAsBytesSync();
        await (FontLoader(family)..addFont(Future.value(ByteData.view(data.buffer)))).load();
      }
    });
    tester.view.physicalSize = const Size(1320, 2868);
    tester.view.devicePixelRatio = 3;
    tester.view.padding = const FakeViewPadding(top: 60, bottom: 60);
    final key = GlobalKey();
    Future<void> settle() async {
      for (var i = 0; i < 8; i++) { await tester.pump(const Duration(milliseconds: 50)); await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80))); }
      await tester.pumpAndSettle();
    }
    Future<void> tap(Finder f) async { await tester.tap(f); await settle(); }
    for (final name in ['daily', 'menu', 'confirm', 'dose']) {
      await tester.pumpWidget(RepaintBoundary(key: key, child: MaterialApp(key: ValueKey(name), debugShowCheckedModeBanner: false, theme: appTheme,
        home: name == 'medicines' ? const Scaffold() : LogTodayScreen(selectedPatient: patient))));
      await settle();
      final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
      switch (name) {
        case 'medicine': await tap(find.text('İlaç'));
        case 'fluid': await tap(find.text('Sıvı Alımı')); await tap(find.text('Çay')); await tap(find.text('2')); await tap(find.byTooltip('4 yıldız'));
        case 'overview': await tap(find.byTooltip('Geçmiş / Raporlar')); await tap(find.text('Genel Bakış'));
        case 'daily' || 'menu' || 'confirm' || 'dose': await tap(find.byTooltip('Geçmiş / Raporlar')); if (name != 'daily') { await tap(find.byTooltip(RegExp(name == 'dose' ? 'Metformin.*seçenekler' : 'TA .*seçenekler'))); if (name != 'menu') await tap(find.text('Sil')); }
        case 'medicines': nav.push(MaterialPageRoute<void>(builder: (_) => const MedicationManagerScreen(patientId: 'p'))); await settle();
        case 'patient': await tap(find.byTooltip('Hasta bilgileri'));
      }
      await tester.runAsync(() async {
        final image = await (tester.renderObject(find.byKey(key)) as dynamic).toImage(pixelRatio: 3.0) as ui.Image;
        final b64 = base64Encode((await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
        for (var i = 0; i * 800 < b64.length; i++) {
          // ignore: avoid_print
          print('SHOT $name $i ${b64.substring(i * 800, (i * 800 + 800).clamp(0, b64.length))}');
        }
      });
    }
    debugDisableShadows = true;
  }, timeout: const Timeout(Duration(minutes: 5)));
}
