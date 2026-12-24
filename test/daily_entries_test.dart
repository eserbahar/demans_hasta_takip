// Runs the real screens against an in-memory stand-in for the Supabase REST
// API. Like the real API it returns only the columns a query asks for.
import 'dart:async';
import 'dart:convert';

import 'package:demans_1/config/birth_date.dart';
import 'package:demans_1/config/drinks.dart';
import 'package:demans_1/config/activity_categories.dart';
import 'package:demans_1/models/overview.dart';
import 'package:demans_1/models/patient.dart';
import 'package:demans_1/screens/entries/vitals_entry_dialog.dart';
import 'package:demans_1/screens/journal_screen.dart';
import 'package:demans_1/screens/log_today_screen.dart';
import 'package:demans_1/screens/patient_detail_screen.dart';
import 'package:demans_1/screens/patient_selection_screen.dart';
import 'package:demans_1/widgets/star_rating.dart';
import 'package:demans_1/widgets/trend_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:http/http.dart' as http;
// ignore: depend_on_referenced_packages
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const patient = RemotePatient(
  id: 'p1',
  fullName: 'Test Hasta',
  birthDate: null,
  medicalConditions: [],
);

class FakeSupabase extends http.BaseClient {
  final tables = <String, List<Map<String, dynamic>>>{};
  bool offline = false;
  String? failingTable;
  Duration delay = Duration.zero;
  int _nextId = 0;

  List<Map<String, dynamic>> rows(String table) => tables.putIfAbsent(table, () => []);

  void reset() {
    tables.clear();
    offline = false;
    failingTable = null;
    delay = Duration.zero;
    rows('medications').add({
      'id': 'm1',
      'patient_id': 'p1',
      'name': 'Coraspin',
      'dosage': '100mg',
      'time_slot': 'Sabah',
      'scheduled_time': '09:00:00',
      'is_active': true,
    });
  }

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    if (offline || request.url.pathSegments.last == failingTable) throw http.ClientException('offline', request.url);
    var data = _handle(request, request is http.Request ? request.body : '');
    final wantsObject = (request.headers['Accept'] ?? '').contains('vnd.pgrst.object');
    if (wantsObject && data is List) data = data.single;
    final bytes = utf8.encode(jsonEncode(data));
    return http.StreamedResponse(
      Stream.value(bytes),
      200,
      contentLength: bytes.length,
      request: request,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  }

  Object? _handle(http.BaseRequest request, String body) {
    if (request.url.pathSegments.first == 'auth') return _session();
    final table = request.url.pathSegments.last;
    if (table == 'update_medication') {
      // Only what the test needs; the real function is plain SQL (006).
      final params = jsonDecode(body) as Map<String, dynamic>;
      final edited = rows('medications').where((m) => (params['p_ids'] as List).contains(m['id']));
      for (final (i, row) in edited.indexed) {
        row['name'] = params['p_name'];
        row['dosage'] = params['p_dosage'];
        row['meal_timing'] = params['p_meal_timing'];
        row['scheduled_time'] = '${(params['p_times'] as List)[i]}:00';
      }
      return null;
    }
    final query = request.url.queryParametersAll;
    final matching = rows(table).where((row) => _matches(row, query)).toList();

    switch (request.method) {
      case 'POST':
        final decoded = jsonDecode(body);
        for (final row in decoded is List ? decoded : [decoded]) {
          rows(table).add({
            'id': 'row${_nextId++}',
            'logged_at': DateTime.now().toUtc().toIso8601String(),
            'is_active': true,
            ...row as Map<String, dynamic>,
          });
        }
        return query.containsKey('select') ? [rows(table).last] : null;
      case 'PATCH':
        for (final row in matching) {
          row.addAll(jsonDecode(body) as Map<String, dynamic>);
        }
        return query.containsKey('select') ? matching : null;
      case 'DELETE':
        rows(table).removeWhere(matching.contains);
        return null;
      default:
        final select = query['select']!.single;
        final columns = select.replaceAll(RegExp(r',\w+\(.*?\)'), '').split(',');
        if (query['order']?.single.startsWith('logged_at.desc') ?? false) {
          matching.sort(
            (a, b) => DateTime.parse(b['logged_at'] as String)
                .compareTo(DateTime.parse(a['logged_at'] as String)),
          );
        }
        final offset = int.parse(query['offset']?.single ?? '0');
        final limit = int.parse(query['limit']?.single ?? '1000');
        return [
          for (final row in matching.skip(offset).take(limit))
            {
              for (final column in columns) column: row[column],
            },
        ];
    }
  }

  bool _matches(Map<String, dynamic> row, Map<String, List<String>> query) {
    for (final MapEntry(key: column, value: filters) in query.entries) {
      if (const {'select', 'order', 'columns', 'offset', 'limit'}.contains(column)) continue;
      for (final filter in filters) {
        final dot = filter.indexOf('.');
        final value = filter.substring(dot + 1);
        final ok = switch (filter.substring(0, dot)) {
          'eq' => '${row[column]}' == value,
          'in' => value.replaceAll(RegExp('[(")]'), '').split(',').contains('${row[column]}'),
          'gte' => !DateTime.parse(row[column] as String).isBefore(DateTime.parse(value)),
          'lt' => DateTime.parse(row[column] as String).isBefore(DateTime.parse(value)),
          final op => throw UnsupportedError(op),
        };
        if (!ok) return false;
      }
    }
    return true;
  }

  Object _session() {
    final expiresAt =
        DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000;
    String part(Object value) =>
        base64Url.encode(utf8.encode(jsonEncode(value))).replaceAll('=', '');
    final header = part({'alg': 'HS256', 'typ': 'JWT'});
    final payload = part({'sub': 'u1', 'exp': expiresAt});
    return {
      'access_token': '$header.$payload.${part('x')}',
      'token_type': 'bearer',
      'expires_in': 3600,
      'refresh_token': 'r',
      'user': {
        'id': 'u1',
        'aud': 'authenticated',
        'email': 'a@b.c',
        'app_metadata': <String, dynamic>{},
        'user_metadata': <String, dynamic>{},
        'created_at': '2026-01-01T00:00:00Z',
      },
    };
  }
}

final backend = FakeSupabase();

void useLargeScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(1400, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> openPatient(WidgetTester tester) async {
  useLargeScreen(tester);
  await tester.pumpWidget(
    MaterialApp(key: UniqueKey(), home: const LogTodayScreen(selectedPatient: patient)),
  );
  await tester.pumpAndSettle();
}

/// Like [tap], for big answers: those are decoded in an isolate, which the
/// fake clock of a test does not wait for.
Future<void> tapAndLoad(WidgetTester tester, String text) async {
  await tester.tap(find.text(text).last);
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 50));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
  }
  await tester.pumpAndSettle();
}

Future<void> openHistory(WidgetTester tester) async {
  await tester.pumpWidget(
    MaterialApp(key: UniqueKey(), home: const JournalScreen(selectedPatient: patient)),
  );
  await tester.pumpAndSettle();
}

Future<void> tap(WidgetTester tester, String text) async {
  await tester.tap(find.text(text).last);
  await tester.pumpAndSettle();
}

int? tileRating(WidgetTester tester, String label) {
  final tile = find.ancestor(of: find.text(label), matching: find.byType(InkWell)).first;
  final stars = find.descendant(of: tile, matching: find.byType(StarRatingDisplay));
  return tester.widget<StarRatingDisplay>(stars).rating;
}

Future<void> rate(WidgetTester tester, int stars) async {
  await tester.tap(find.byTooltip('$stars yıldız').last);
  await tester.pumpAndSettle();
}

Future<void> giveDose(WidgetTester tester) async {
  await tap(tester, 'İlaç');
  await tap(tester, 'Ver');
  await rate(tester, 3);
  await tap(tester, 'Verildi Olarak Kaydet');
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'https://test.supabase.co',
      publishableKey: 'test',
      httpClient: backend,
      authOptions: const FlutterAuthClientOptions(
        autoRefreshToken: false,
        detectSessionInUri: false,
        localStorage: EmptyLocalStorage(),
      ),
    );
    await Supabase.instance.client.auth.signInWithPassword(email: 'a@b.c', password: 'x');
  });
  setUp(backend.reset);

  testWidgets('vitals: stars update after saving and after reopening', (tester) async {
    await openPatient(tester);
    await tap(tester, 'Ateş/Nabız/Tansiyon');
    await tester.enterText(find.widgetWithText(TextField, 'Ateş'), '36,6');
    await tester.enterText(find.widgetWithText(TextField, 'Büyük'), '128');
    await tester.enterText(find.widgetWithText(TextField, 'Küçük'), '82');
    await rate(tester, 3);
    await tap(tester, 'Kaydet');
    expect(tileRating(tester, 'Ateş/Nabız/Tansiyon'), 3);
    expect(find.text('36.6°C · TA 128/82'), findsOneWidget);
    expect(backend.rows('vitals_entries').single['bp_systolic'], 128);
    await openPatient(tester);
    expect(tileRating(tester, 'Ateş/Nabız/Tansiyon'), 3);
  });

  testWidgets('every other form saves and shows its stars', (tester) async {
    await openPatient(tester);
    for (final (label, choices, button) in [
      ('Beslenme', ['Öğle'], 'Kaydet'),
      ('Sıvı Alımı', ['Çay', '1½'], 'Ekle'),
      ('İdrar Çıkışı', ['Normal'], 'Ekle'),
      ('Dışkılama', ['Yumuşak'], 'Kaydet'),
      ('Fiziksel Aktivite', <String>[], 'Kaydet'),
      ('Zihinsel Aktivite', <String>[], 'Kaydet'),
      ('Sosyal Aktivite', <String>[], 'Kaydet'),
    ]) {
      expect(tileRating(tester, label), isNull, reason: label);
      await tap(tester, label);
      for (final choice in choices) {
        await tap(tester, choice);
      }
      await rate(tester, 3);
      await tap(tester, button);
      expect(tileRating(tester, label), 3, reason: label);
    }
    expect(backend.rows('nutrition_entries').single['meal_type'], 'Öğle');
    expect(backend.rows('nutrition_entries').single['portion_percent'], isNull);
    expect(backend.rows('fluid_entries').single['type'], 'Çay');
    expect(backend.rows('fluid_entries').single['amount_ml'], 150);
    expect(backend.rows('urine_entries').single['status'], 'Normal');
    // Entries from older versions keep their amount in the history.
    backend.rows('urine_entries').add({...backend.rows('urine_entries').single, 'amount_ml': 150});
    expect(backend.rows('bowel_entries').single['consistency'], 'Yumuşak');
    await openHistory(tester);
    expect(find.text('Normal'), findsOneWidget);
    expect(find.text('Normal · 150 ml'), findsOneWidget);
    expect(find.text('1½ çay bardağı Çay (150 ml)'), findsOneWidget);
  });

  testWidgets('missing required fields are marked and nothing is saved', (tester) async {
    await openPatient(tester);
    const summary = 'Kırmızıyla işaretli zorunlu alanları tamamlayın.';
    for (final (label, button, table, errors) in [
      ('Beslenme', 'Kaydet', 'nutrition_entries', ['Öğün seçin.']),
      ('Sıvı Alımı', 'Ekle', 'fluid_entries', ['İçecek türünü seçin.', 'Miktarı seçin.']),
      ('İdrar Çıkışı', 'Ekle', 'urine_entries', ['İdrar durumunu seçin.']),
      ('Dışkılama', 'Kaydet', 'bowel_entries', ['Kıvam seçin.']),
      ('Sosyal Aktivite', 'Kaydet', 'activity_entries', <String>[]),
      ('Ateş/Nabız/Tansiyon', 'Kaydet', 'vitals_entries', ['En az bir ölçüm (ateş, nabız veya tansiyon) girin.']),
    ]) {
      await tap(tester, label);
      expect(find.text('Yıldız seçin.'), findsNothing, reason: label);
      await tap(tester, button);
      for (final error in [...errors, 'Yıldız seçin.', summary]) {
        expect(find.text(error), findsOneWidget, reason: '$label: $error');
      }
      await rate(tester, 5);
      expect(find.text('Yıldız seçin.'), findsNothing, reason: label);
      expect(find.text(summary), errors.isEmpty ? findsNothing : findsOneWidget, reason: label);
      expect(backend.rows(table), isEmpty, reason: label);
      await tap(tester, 'İptal');
    }
  });

  testWidgets('a given dose is still given after closing and reopening', (tester) async {
    await openPatient(tester);
    await giveDose(tester);
    expect(find.text('Verildi:'), findsOneWidget);

    await tap(tester, 'Kapat');
    expect(tileRating(tester, 'İlaç'), 3);
    await tap(tester, 'İlaç');
    expect(find.text('Verildi:'), findsOneWidget);
    expect(find.text('Bekleyen:'), findsNothing);

    await openPatient(tester);
    await tap(tester, 'İlaç');
    expect(find.text('Verildi:'), findsOneWidget);
    expect(find.text('Ver'), findsNothing);
  });

  testWidgets('a cancelled dose is pending again and leaves the history', (tester) async {
    await openPatient(tester);
    await giveDose(tester);
    await openHistory(tester);
    expect(find.text('Coraspin 100mg'), findsOneWidget);

    await openPatient(tester);
    await tap(tester, 'İlaç');
    await tap(tester, 'İptal Et');
    await tap(tester, 'Evet, İptal Et');
    expect(find.text('Bekleyen:'), findsOneWidget);
    await openPatient(tester);
    expect(tileRating(tester, 'İlaç'), isNull);
    await tap(tester, 'İlaç');
    expect(find.text('Bekleyen:'), findsOneWidget);

    await openHistory(tester);
    expect(find.text('Coraspin 100mg'), findsNothing);
  });

  testWidgets('a deleted medication stays deleted, a new one appears', (tester) async {
    await openPatient(tester);
    await tap(tester, 'İlaç');
    await tap(tester, 'İlaçları Yönet');
    await tester.tap(find.byTooltip('Coraspin ilacını sil'));
    await tester.pumpAndSettle();
    await tap(tester, 'Vazgeç');
    expect(backend.rows('medications').single['is_active'], isTrue);
    await tester.tap(find.byTooltip('Coraspin ilacını sil'));
    await tester.pumpAndSettle();
    await tap(tester, 'Sil');
    expect(backend.rows('medications').single['is_active'], isFalse);

    await tap(tester, 'İlaç Ekle');
    await tap(tester, 'İlacı Kaydet');
    expect(find.text('İlaç adını girin.'), findsOneWidget);
    expect(find.text('En az bir saat seçin.'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, 'İlaç adı *'), 'Aricept');
    await tap(tester, 'İlacı Kaydet');
    expect(find.text('En az bir saat seçin.'), findsOneWidget);
    await tap(tester, 'Tok karnına');
    await tap(tester, '18:00');
    await tap(tester, '08:00');
    await tap(tester, 'Başka saat');
    await tap(tester, 'Tamam');
    await tap(tester, 'İlacı Kaydet');
    final added = backend.rows('medications').skip(1).toList();
    expect([for (final row in added) row['scheduled_time']], ['08:00', '09:00', '18:00']);
    expect([for (final row in added) row['time_slot']], ['Sabah', 'Sabah', 'Akşam']);
    expect({for (final row in added) row['dosage']}, {'1 doz'});
    expect({for (final row in added) row['meal_timing']}, {'tok'});
    expect(find.text('1 doz · Tok karnına'), findsOneWidget);
    expect(find.text('Aricept'), findsOneWidget);

    await tap(tester, 'İlaç Ekle');
    await tester.enterText(find.widgetWithText(TextField, 'İlaç adı *'), 'aricept');
    await tap(tester, '08:00');
    await tap(tester, 'İlacı Kaydet');
    expect(find.text('Bu ilaç 08:00 için zaten ekli.'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('09:00 saatini sil'));
    await tester.pumpAndSettle();
    await tap(tester, 'Sil');
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('İlaç Takibi'), findsOneWidget);
    expect(find.textContaining('Coraspin'), findsNothing);
    expect(find.text('Saat 08:00 · Tok karnına'), findsOneWidget);
    expect(find.textContaining('Saat 09:00'), findsNothing);
    expect(find.text('Saat 18:00 · Tok karnına'), findsOneWidget);
  });

  testWidgets('editing a medication leaves given doses as they were', (tester) async {
    await openPatient(tester);
    await tap(tester, 'İlaç');
    await tap(tester, 'Ver');
    await rate(tester, 4);
    await tap(tester, 'Verildi Olarak Kaydet');
    expect(backend.rows('medication_logs').single['dosage'], '100mg');

    await tap(tester, 'İlaçları Yönet');
    await tester.tap(find.byTooltip('Coraspin ilacını düzenle'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Doz'), '300mg');
    await tap(tester, 'Aç karnına');
    await tap(tester, 'Değişiklikleri Kaydet');
    expect(find.text('300mg · Aç karnına'), findsOneWidget);
    // Opening it again shows the choice, and a second tap clears it.
    await tester.tap(find.byTooltip('Coraspin ilacını düzenle'));
    await tester.pumpAndSettle();
    await tap(tester, 'Aç karnına');
    await tap(tester, 'Değişiklikleri Kaydet');
    expect(find.text('300mg'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Given today with the old dose, and still shown that way.
    expect(find.text('Coraspin 100mg'), findsOneWidget);
    await tap(tester, 'İptal Et');
    await tap(tester, 'Evet, İptal Et');
    expect(find.text('Coraspin 300mg'), findsOneWidget);
    await tap(tester, 'Ver');
    await rate(tester, 4);
    await tap(tester, 'Verildi Olarak Kaydet');
    expect(
      [for (final log in backend.rows('medication_logs')) log['dosage']],
      ['100mg', '300mg', '300mg'],
    );
    // The history reads the stored dose, not the current one.
    backend.rows('medications').single['dosage'] = '500mg';
    await openHistory(tester);
    expect(find.textContaining('300mg'), findsWidgets);
    expect(find.textContaining('500mg'), findsNothing);
  });

  testWidgets('offline: saving shows an error and can be retried', (tester) async {
    await openPatient(tester);
    await tap(tester, 'Beslenme');
    await tap(tester, 'Akşam');
    await rate(tester, 3);
    backend.offline = true;
    await tester.tap(find.text('Kaydet'));
    await tester.pump(const Duration(seconds: 20));
    await tester.pumpAndSettle();
    expect(find.textContaining('Kaydedilemedi'), findsOneWidget);
    backend.offline = false;
    await tap(tester, 'Kaydet');
    expect(backend.rows('nutrition_entries'), hasLength(1));
    expect(tileRating(tester, 'Beslenme'), 3);
  });

  testWidgets('offline: loading ends and doses are never listed as pending', (tester) async {
    useLargeScreen(tester);
    backend.offline = true;
    await tester.pumpWidget(const MaterialApp(home: LogTodayScreen(selectedPatient: patient)));
    await tester.pump(const Duration(seconds: 20));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Tekrar dene'), findsOneWidget);
    await tester.tap(find.text('İlaç'));
    await tester.pump(const Duration(seconds: 20));
    await tester.pump(const Duration(seconds: 1));
    expect(find.textContaining('İlaç durumu yüklenemedi'), findsOneWidget);
    expect(find.text('Ver'), findsNothing);
    backend.offline = false;
    await tap(tester, 'Tekrar dene');
    expect(find.text('Tekrar dene'), findsNothing);
  });

  testWidgets('tapping save twice stores one entry', (tester) async {
    await openPatient(tester);
    await tap(tester, 'Sıvı Alımı');
    await tap(tester, 'Su');
    await tap(tester, '1');
    await rate(tester, 3);
    backend.delay = const Duration(seconds: 1);
    await tester.tap(find.text('Ekle'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('Ekle'));
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 5));
    expect(backend.rows('fluid_entries'), hasLength(1));
  });

  for (final (name, size, textScale) in const [
    ('iPhone', Size(393, 852), 1.0),
    ('iPhone with larger text', Size(393, 852), 1.3),
    ('small iPhone', Size(375, 667), 1.0),
  ]) {
    testWidgets('tiles fit without overflow on $name', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.view.padding = const FakeViewPadding(top: 59, bottom: 34);
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(const MaterialApp(home: LogTodayScreen(selectedPatient: patient)));
      await tester.pumpAndSettle();
      final lastTile = find.ancestor(of: find.text('Sosyal Aktivite'), matching: find.byType(InkWell));
      if (size.height > 800) {
        final gap = size.height - 34 - tester.getRect(lastTile.first).bottom;
        expect(gap, inInclusiveRange(0, 16));
      }
    });
  }

  testWidgets('adds a patient, explains mistakes and never duplicates on retry', (tester) async {
    useLargeScreen(tester);
    backend.rows('profiles').add({'id': 'u1', 'role': 'caregiver'});
    await tester.pumpWidget(const MaterialApp(home: PatientSelectionScreen()));
    await tester.pumpAndSettle();
    await tap(tester, 'Hasta Ekle');

    Future<void> type(String label, String text) async {
      await tester.enterText(find.widgetWithText(TextFormField, label).last, text);
      await tester.pumpAndSettle();
    }

    await type('Doğum tarihi', '31021948');
    await type('Telefon', '12');
    await tap(tester, 'Hastayı Kaydet');
    expect(find.text('Ad soyad zorunludur.'), findsOneWidget);
    expect(find.textContaining('Geçerli bir tarih'), findsOneWidget);
    expect(find.textContaining('Geçerli bir telefon'), findsOneWidget);
    expect(backend.rows('patients'), isEmpty);

    await type('Ad soyad *', ' Fatma Demir ');
    await type('Doğum tarihi', '14051948');
    expect(find.text('14.05.1948'), findsOneWidget);
    expect(find.textContaining('yaşında'), findsOneWidget);
    await tester.tap(find.text('Kan grubu'));
    await tester.pumpAndSettle();
    await tap(tester, 'A Rh+');
    await tap(tester, 'Alzheimer');
    await type('Diğer rahatsızlıklar', 'Astım, , Romatizma');
    await type('Ad soyad', 'Ali Demir');
    await type('Telefon', '0532 123 45 67');

    backend.failingTable = 'patient_access';
    await tester.tap(find.text('Hastayı Kaydet'));
    await tester.pump(const Duration(seconds: 20));
    await tester.pumpAndSettle();
    expect(find.textContaining('Kaydedilemedi'), findsOneWidget);
    backend.failingTable = null;
    await tap(tester, 'Hastayı Kaydet');

    final saved = backend.rows('patients').single;
    expect(saved['full_name'], 'Fatma Demir');
    expect(saved['birth_date'], '1948-05-14');
    expect(saved['blood_type'], 'A+');
    expect(saved['medical_conditions'], ['Alzheimer', 'Astım', 'Romatizma']);
    expect(saved['emergency_contact'], 'Ali Demir, 0532 123 45 67');
    expect(backend.rows('patient_access').single['patient_id'], saved['id']);
    expect(find.text('Fatma Demir'), findsOneWidget);
  });

  testWidgets('shows and edits a patient, and the new name appears everywhere', (tester) async {
    useLargeScreen(tester);
    backend.rows('patients').add({
      'id': 'p1',
      'full_name': 'Fatma Demr',
      'birth_date': '1948-05-14',
      'blood_type': '0-',
      'medical_conditions': ['Alzheimer', 'Astım'],
      'emergency_contact': 'Ali Demir (oğlu) 0532 123 45 67',
      'caregiver_name': 'Ayşe',
      'notes': null,
    });
    await tester.pumpWidget(const MaterialApp(home: PatientSelectionScreen()));
    await tester.pumpAndSettle();
    // The only patient opens without choosing.
    expect(find.byType(LogTodayScreen), findsOneWidget);
    await tester.tap(find.byTooltip('Hasta bilgileri'));
    await tester.pumpAndSettle();
    for (final text in ['0 Rh-', 'Ali Demir (oğlu)', 'Ara: 0532 123 45 67', 'Astım', 'Belirtilmedi']) {
      expect(find.text(text), findsOneWidget, reason: text);
    }

    await tester.tap(find.byTooltip('Düzenle'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, 'Ad soyad *'), 'Fatma Demir');
    await tap(tester, 'Hipertansiyon');
    await tap(tester, 'Değişiklikleri Kaydet');

    final saved = backend.rows('patients').single;
    expect(saved['full_name'], 'Fatma Demir');
    expect(saved['birth_date'], '1948-05-14');
    expect(saved['blood_type'], '0-');
    expect(saved['medical_conditions'], ['Alzheimer', 'Hipertansiyon', 'Astım']);
    expect(saved['emergency_contact'], 'Ali Demir (oğlu), 0532 123 45 67');
    expect(find.byType(PatientDetailScreen), findsOneWidget);
    expect(find.text('Fatma Demir'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(LogTodayScreen), findsOneWidget);
    expect(find.text('Fatma Demir'), findsOneWidget);
    await tester.tap(find.byTooltip('Hasta değiştir'));
    await tester.pumpAndSettle();
    expect(find.byType(PatientSelectionScreen), findsOneWidget);
    expect(find.byType(LogTodayScreen), findsNothing);
    expect(find.text('Fatma Demir'), findsOneWidget);
  });

  testWidgets('with two patients the list is shown first', (tester) async {
    for (final (id, name) in [('p1', 'Ali Demir'), ('p2', 'Fatma Demir')]) {
      backend.rows('patients').add({'id': id, 'full_name': name, 'medical_conditions': <String>[]});
    }
    await tester.pumpWidget(const MaterialApp(home: PatientSelectionScreen()));
    await tester.pumpAndSettle();
    expect(find.byType(LogTodayScreen), findsNothing);
    await tap(tester, 'Fatma Demir');
    expect(find.byType(LogTodayScreen), findsOneWidget);
  });

  test('emergency contacts are split into name and phone', () {
    (String, String) split(String? text) {
      final parts = RemotePatient(
        id: 'p',
        fullName: 'x',
        birthDate: null,
        medicalConditions: const [],
        emergencyContact: text,
      ).emergencyContactParts;
      return (parts.name, parts.phone);
    }

    expect(split(null), ('', ''));
    expect(split('Ali Demir'), ('Ali Demir', ''));
    expect(split('Ali, 0532 123 45 67'), ('Ali', '0532 123 45 67'));
    expect(split('Ali - +90 (532) 123-45-67'), ('Ali', '+90 (532) 123-45-67'));
    expect(split('05321234567'), ('', '05321234567'));
  });

  testWidgets('leaving a half-filled patient form asks first', (tester) async {
    useLargeScreen(tester);
    await tester.pumpWidget(const MaterialApp(home: PatientSelectionScreen()));
    await tester.pumpAndSettle();
    await tap(tester, 'Hasta Ekle');
    await tester.enterText(find.widgetWithText(TextFormField, 'Ad soyad *'), 'Fatma');
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tap(tester, 'Düzenlemeye devam et');
    expect(find.text('Hastayı Kaydet'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tap(tester, 'Çık');
    expect(find.text('Hastayı Kaydet'), findsNothing);
    expect(backend.rows('patients'), isEmpty);
  });

  testWidgets('entries of today and earlier days can be deleted', (tester) async {
    useLargeScreen(tester);
    final now = DateTime.now();
    String at(int daysAgo, int minute) =>
        DateTime(now.year, now.month, now.day - daysAgo, 0, minute).toUtc().toIso8601String();
    backend.rows('vitals_entries').addAll([
      for (final (id, days, high) in [('v1', 1, 182), ('v2', 1, 128), ('v3', 0, 131)])
        {
          'id': id, 'patient_id': 'p1', 'rating': 4, 'logged_at': at(days, high ~/ 10),
          'temperature_c': null, 'pulse_bpm': null, 'bp_systolic': high, 'bp_diastolic': 80,
        },
    ]);
    List<Object?> left() => [for (final row in backend.rows('vitals_entries')) row['id']];
    Future<void> openMenu(String title) async {
      await tester.tap(find.byTooltip(RegExp('$title: seçenekler')));
      await tester.pumpAndSettle();
      await tap(tester, 'Sil');
    }

    await openHistory(tester);
    await tap(tester, 'Genel Bakış');
    expect(find.text('Ortalama 147/80'), findsOneWidget);
    await tap(tester, 'Günlük');
    await tester.tap(find.byIcon(Icons.chevron_left));
    await tester.pumpAndSettle();

    await openMenu('TA 182/80');
    await tap(tester, 'Vazgeç');
    expect(left(), ['v1', 'v2', 'v3']);

    await openMenu('TA 182/80');
    await tap(tester, 'Sil');
    expect(left(), ['v2', 'v3']);
    expect(find.text('TA 182/80'), findsNothing);
    expect(find.text('TA 128/80'), findsOneWidget);
    await tap(tester, 'Genel Bakış');
    expect(find.text('Ortalama 130/80'), findsOneWidget);

    await tap(tester, 'Günlük');
    backend.offline = true;
    await openMenu('TA 128/80');
    await tester.tap(find.text('Sil').last);
    await tester.pump(const Duration(seconds: 20));
    await tester.pump(const Duration(seconds: 1));
    expect(find.textContaining('Kayıt silinemedi'), findsOneWidget);
    expect(find.text('TA 128/80'), findsOneWidget);
    expect(left(), ['v2', 'v3']);
  });

  testWidgets('a deleted dose is pending again', (tester) async {
    await openPatient(tester);
    await giveDose(tester);
    await tap(tester, 'Kapat');
    expect(tileRating(tester, 'İlaç'), 3);
    await tester.tap(find.byTooltip('Geçmiş / Raporlar'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(RegExp('Coraspin 100mg: seçenekler')));
    await tester.pumpAndSettle();
    await tap(tester, 'Sil');
    expect(find.textContaining('İlaç gerçekten verildiyse silmeyin'), findsOneWidget);
    await tap(tester, 'Sil');
    expect(backend.rows('medication_logs'), isEmpty);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(tileRating(tester, 'İlaç'), isNull);
    await tap(tester, 'İlaç');
    expect(find.text('Bekleyen:'), findsOneWidget);
  });

  testWidgets('the overview shows trends and opens a day', (tester) async {
    useLargeScreen(tester);
    final now = DateTime.now();
    String at(int daysAgo, int hour) =>
        DateTime(now.year, now.month, now.day - daysAgo, hour).toUtc().toIso8601String();
    // More rows than one page, all on one day.
    for (var i = 0; i < 600; i++) {
      backend.rows('fluid_entries').add(
          {'patient_id': 'p1', 'amount_ml': 2, 'type': 'Su', 'rating': 4, 'logged_at': at(3, 10)});
    }
    backend.rows('fluid_entries')
      ..add({'patient_id': 'p1', 'amount_ml': 800, 'type': 'Su', 'rating': 4, 'logged_at': at(2, 10)})
      ..add({'patient_id': 'p1', 'amount_ml': 9000, 'type': 'Su', 'rating': 4, 'logged_at': at(20, 10)});
    await openHistory(tester);
    expect(find.text('Bu kategoride kayıt yok.'), findsWidgets);

    await tapAndLoad(tester, 'Genel Bakış');
    expect(find.text('Günde ortalama 1.000 ml'), findsOneWidget);
    expect(find.text('7 günün 2 gününde kayıt var · 4 yıldız'), findsOneWidget);
    expect(find.textContaining('Bu dönemde kayıt yok: İlaç, '), findsOneWidget);

    await tester.tapAt(tester.getCenter(find.byType(TrendChart)));
    await tester.pumpAndSettle();
    expect(find.text('1.200 ml'), findsOneWidget);
    await tapAndLoad(tester, 'Günü aç');
    expect(find.text('2 ml Su'), findsWidgets);

    await tap(tester, 'Genel Bakış');
    await tapAndLoad(tester, '30 gün');
    expect(find.text('30 günün 3 gününde kayıt var · 4 yıldız'), findsOneWidget);

    backend.offline = true;
    await tap(tester, '90 gün');
    expect(find.textContaining('Kayıtlar yüklenemedi'), findsOneWidget);
    backend.offline = false;
    await tapAndLoad(tester, 'Tekrar dene');
    expect(find.text('90 günün 3 gününde kayıt var · 4 yıldız'), findsOneWidget);
  });

  testWidgets('the overview is shared as a PDF', (tester) async {
    useLargeScreen(tester);
    const channel = MethodChannel('net.nfet.printing');
    final messenger = tester.binding.defaultBinaryMessenger;
    MethodCall? shared;
    messenger.setMockMethodCallHandler(channel, (call) async {
      shared = call;
      return 1;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final now = DateTime.now().toUtc().toIso8601String();
    backend.rows('fluid_entries').add(
        {'patient_id': 'p1', 'amount_ml': 800, 'type': 'Su', 'rating': 4, 'logged_at': now});
    backend.rows('vitals_entries').add({
      'patient_id': 'p1', 'rating': 4, 'logged_at': now, 'temperature_c': 36.6,
      'pulse_bpm': 70, 'bp_systolic': 120, 'bp_diastolic': 80,
    });
    await openHistory(tester);
    await tap(tester, 'Genel Bakış');
    for (var tries = 0; tries < 3 && shared == null; tries++) {
      await tapAndLoad(tester, tries == 0 ? 'PDF olarak paylaş' : 'Genel Bakış');
    }
    final arguments = shared!.arguments as Map;
    expect(shared!.method, 'sharePdf');
    expect(arguments['name'], startsWith('bakim-ozeti-'));
    expect(ascii.decode((arguments['doc'] as Uint8List).sublist(0, 4)), '%PDF');
    expect(find.text('PDF olarak paylaş'), findsOneWidget);

    // Without a connection the medicines are unknown, so nothing is shared.
    shared = null;
    backend.offline = true;
    await tester.tap(find.text('PDF olarak paylaş'));
    // The client retries for a while before giving up.
    final failed = find.textContaining('PDF oluşturulamadı');
    for (var i = 0; i < 40 && failed.evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }
    expect(failed, findsOneWidget);
    expect(shared, isNull);
  });

  test('overview: cancelled doses, unfinished days and missing amounts', () {
    final today = DateTime(2026, 12, 23, 15);
    Map<String, dynamic> row(int day, int hour, Map<String, dynamic> values) =>
        {'logged_at': DateTime(2026, 12, day, hour).toUtc().toIso8601String(), 'rating': 3, ...values};
    final overview = Overview.fromRows(today, 7, {
      'medication_logs': [
        for (final (day, hour, status) in [
          (16, 23, 'taken'), // Before the period.
          (17, 0, 'taken'),
          (21, 9, 'taken'),
          (22, 9, 'taken'),
          (22, 10, 'cancelled'),
        ])
          row(day, hour, {'medication_id': 'm1', 'status': status}),
      ],
      'fluid_entries': [row(21, 8, {'amount_ml': 1000}), row(23, 8, {'amount_ml': 200})],
      'urine_entries': [row(23, 8, {'amount_ml': 300}), row(23, 12, {})],
      'bowel_entries': [],
      'nutrition_entries': [
        row(22, 8, {'portion_percent': 100}),
        row(22, 13, {'portion_percent': 50}),
        row(22, 19, {'portion_percent': null}),
      ],
      'activity_entries': [row(20, 8, {'category': 'physical', 'duration_minutes': null})],
      'vitals_entries': [
        row(20, 8, {'temperature_c': 36.6, 'pulse_bpm': null, 'bp_systolic': 120, 'bp_diastolic': 80}),
      ],
    });
    List<int> entries(ActivityCategoryId id) =>
        [for (final day in overview.trends[id]!.days) day.entries];

    expect(overview.dayAt(0), DateTime(2026, 12, 17));
    // The cancellation on the 22nd leaves the earlier days alone.
    expect(entries(ActivityCategoryId.medication), [1, 0, 0, 0, 1, 0, 0]);
    expect(overview.trends[ActivityCategoryId.fluid]!.dailyAverage, 1000);
    expect(overview.trends[ActivityCategoryId.urine]!.dailyAverage, 2);
    expect(overview.trends[ActivityCategoryId.nutrition]!.days[5].average, 75);
    expect(entries(ActivityCategoryId.physical), [0, 0, 0, 1, 0, 0, 0]);
    expect(overview.trends[ActivityCategoryId.physical]!.days[3].total, isNull);
    expect(overview.bloodPressure.single.second, 80);
    expect(overview.pulse, isEmpty);
    expect(formatNumber(1234567.25, decimals: 1), anyOf('1.234.567,3', '1.234.567,2'));
    expect(formatNumber(36), '36');
  });

  test('drinks are described in glasses when the amount fits', () {
    expect(describeDrink('Su', vesselMl('Su', 1)), '1 bardak Su (200 ml)');
    expect(describeDrink('Çorba', vesselMl('Çorba', 0.5)), '½ kase Çorba (125 ml)');
    expect(describeDrink('Su', 150), '150 ml Su');
    expect(describeDrink('Kahve', 200), '200 ml Kahve');
  });

  test('birth dates and ages', () {
    expect(parseBirthDate('29.02.1948'), DateTime(1948, 2, 29));
    for (final invalid in ['29.02.1949', '14.13.1948', '14.05.48', '01.01.1899', '01.01.2999']) {
      expect(parseBirthDate(invalid), isNull, reason: invalid);
    }
    expect(ageOn(DateTime(2026, 5, 13), DateTime(1948, 5, 14)), 77);
    expect(ageOn(DateTime(2026, 5, 14), DateTime(1948, 5, 14)), 78);
  });

  test('vitals are validated instead of silently dropped', () {
    String? error(String t, String p, String s, String d) =>
        parseVitals(temperature: t, pulse: p, systolic: s, diastolic: d).$2;
    expect(error('36,6', '72', '120', '80'), isNull);
    expect(error('', '', '', ''), contains('En az bir'));
    expect(error('36.6', '7x', '', ''), contains('Nabız'));
    expect(error('366', '', '', ''), contains('Ateş'));
    expect(error('', '', '12', '8'), contains('Büyük tansiyon'));
    expect(error('', '', '80', '120'), contains('yer değiştirmiş'));
    expect(error('', '', '120', ''), contains('birlikte'));
  });
}
