// Runs the login, sign-up, password reset and account deletion screens against an in-memory stand-in for the
// Supabase auth API.
import 'dart:convert';

import 'package:demans_1/main.dart';
import 'package:demans_1/screens/password_reset_screen.dart';
import 'package:demans_1/screens/patient_selection_screen.dart';
import 'package:demans_1/screens/sign_up_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:http/http.dart' as http;
// ignore: depend_on_referenced_packages
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class FakeAuth extends http.BaseClient {
  final requests = <(String, Map<String, dynamic>)>[];
  String? registeredEmail;
  String? deletionRequestedAt;
  bool offline = false;

  List<Map<String, dynamic>> sent(String endpoint) =>
      [for (final (path, body) in requests) if (path == endpoint) body];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (offline) throw http.ClientException('offline', request.url);
    final path = request.url.pathSegments.last;
    final raw = request is http.Request ? request.body : '';
    final body =
        (raw.isEmpty ? null : jsonDecode(raw)) as Map<String, dynamic>? ?? <String, dynamic>{};
    requests.add((path, body));
    final (status, data) = _answer(path, body);
    return http.StreamedResponse(
      Stream.value(status == 204 ? <int>[] : utf8.encode(jsonEncode(data))),
      status,
      request: request,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  }

  (int, Object?) _answer(String path, Map<String, dynamic> body) {
    switch (path) {
      case 'signup':
        final known = body['email'] == registeredEmail;
        return (200, _user('${body['email']}', identities: known ? [] : [_identity]));
      case 'verify':
        if (body['token'] != '123456') {
          return (403, {'code': 403, 'error_code': 'otp_expired', 'msg': 'Token has expired'});
        }
        return (200, _session('${body['email']}'));
      case 'user':
        if (body['password'] == 'eski-sifre') {
          return (422, {'code': 422, 'error_code': 'same_password', 'msg': 'same password'});
        }
        return (200, _user('ayse@example.com'));
      case 'profiles':
        return (200, [
          {'deletion_requested_at': deletionRequestedAt},
        ]);
      case 'request_account_deletion':
        deletionRequestedAt = '2026-12-23T10:00:00+00:00';
        return (200, '2027-01-22T10:00:00+00:00');
      case 'cancel_account_deletion':
        deletionRequestedAt = null;
        return (204, null);
      case 'token':
        if (body['password'] == 'dogru-sifre') return (200, _session('${body['email']}'));
        if (body['password'] == 'yanlis-sifre') {
          return (400, {'code': 400, 'error_code': 'invalid_credentials', 'msg': 'invalid'});
        }
        return (400, {'code': 400, 'error_code': 'email_not_confirmed', 'msg': 'not confirmed'});
      case 'patients':
        return (200, <Object>[]);
      default:
        return (200, <String, dynamic>{});
    }
  }

  static const _identity = {
    'id': 'u1',
    'user_id': 'u1',
    'identity_id': 'i1',
    'identity_data': <String, dynamic>{},
    'provider': 'email',
    'created_at': '2026-01-01T00:00:00Z',
    'last_sign_in_at': '2026-01-01T00:00:00Z',
    'updated_at': '2026-01-01T00:00:00Z',
  };

  Map<String, dynamic> _user(String email, {List<Object> identities = const []}) => {
        'id': 'u1',
        'aud': 'authenticated',
        'email': email,
        'app_metadata': <String, dynamic>{},
        'user_metadata': <String, dynamic>{},
        'identities': identities,
        'created_at': '2026-01-01T00:00:00Z',
      };

  Map<String, dynamic> _session(String email) {
    final expiresAt = DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000;
    String part(Object value) =>
        base64Url.encode(utf8.encode(jsonEncode(value))).replaceAll('=', '');
    return {
      'access_token':
          '${part({'alg': 'HS256', 'typ': 'JWT'})}.${part({'sub': 'u1', 'exp': expiresAt})}.${part('x')}',
      'token_type': 'bearer',
      'expires_in': 3600,
      'refresh_token': 'r',
      'user': _user(email),
    };
  }
}

/// The default storage never answers under the test framework's fake clock.
class MemoryStorage extends GotrueAsyncStorage {
  final _items = <String, String>{};

  @override
  Future<String?> getItem({required String key}) async => _items[key];

  @override
  Future<void> setItem({required String key, required String value}) async => _items[key] = value;

  @override
  Future<void> removeItem({required String key}) async => _items.remove(key);
}

final backend = FakeAuth();

Future<void> openLogin(WidgetTester tester) async {
  tester.view.physicalSize = const Size(800, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(key: UniqueKey(), home: const AuthGate()));
  await tester.pumpAndSettle();
}

Future<void> tapText(WidgetTester tester, String text) async {
  await tester.tap(find.text(text).last);
  await tester.pumpAndSettle();
}

Future<void> fillForm(
  WidgetTester tester, {
  String email = 'ayse@example.com',
  String password = 'uzun-sifre',
  String repeat = 'uzun-sifre',
  bool accept = true,
}) async {
  await tapText(tester, 'Hesabınız yok mu? Hesap oluşturun');
  await tester.enterText(find.widgetWithText(TextField, 'Ad Soyad *'), ' Ayşe ');
  await tester.enterText(find.widgetWithText(TextField, 'E-posta *').last, email);
  await tester.enterText(find.widgetWithText(TextField, 'Şifre (en az 8 karakter) *'), password);
  await tester.enterText(find.widgetWithText(TextField, 'Şifre (tekrar) *'), repeat);
  if (accept) await tester.tap(find.byType(Checkbox));
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(ElevatedButton, 'Hesap Oluştur'));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'https://test.supabase.co',
      publishableKey: 'test',
      httpClient: backend,
      authOptions: FlutterAuthClientOptions(
        autoRefreshToken: false,
        detectSessionInUri: false,
        localStorage: const EmptyLocalStorage(),
        pkceAsyncStorage: MemoryStorage(),
      ),
    );
  });
  setUp(() async {
    backend.offline = false;
    backend.registeredEmail = null;
    backend.deletionRequestedAt = null;
    await Supabase.instance.client.auth.signOut(scope: SignOutScope.local);
    backend.requests.clear();
  });

  testWidgets('signs up, rejects a wrong code, then opens the patient list', (tester) async {
    await openLogin(tester);
    await fillForm(tester);
    final data = backend.sent('signup').single['data'] as Map<String, dynamic>;
    expect(data['full_name'], 'Ayşe');
    expect(data['privacy_accepted_at'], isNotNull);
    expect(data.containsKey('role'), isFalse);

    await tester.enterText(find.widgetWithText(TextField, 'Kod'), '000000');
    await tapText(tester, 'Doğrula');
    expect(find.text('Kod hatalı veya süresi dolmuş.'), findsOneWidget);

    await tapText(tester, 'Kodu tekrar gönder');
    expect(backend.sent('resend').single['email'], 'ayse@example.com');

    await tester.enterText(find.widgetWithText(TextField, 'Kod'), '123456');
    await tapText(tester, 'Doğrula');
    expect(find.byType(SignUpScreen), findsNothing);
    expect(find.byType(PatientSelectionScreen), findsOneWidget);
  });

  testWidgets('invalid forms are explained and never sent', (tester) async {
    for (final (email, password, repeat, accept, message) in [
      ('ayse', 'uzun-sifre', 'uzun-sifre', true, 'Geçerli bir e-posta'),
      ('a@b.co', 'kisa', 'kisa', true, 'en az 8 karakter olmalı'),
      ('a@b.co', 'uzun-sifre', 'uzun-sifra', true, 'Şifreler aynı değil'),
      ('a@b.co', 'uzun-sifre', 'uzun-sifre', false, 'onay kutusunu'),
    ]) {
      await openLogin(tester);
      await fillForm(tester, email: email, password: password, repeat: repeat, accept: accept);
      expect(find.textContaining(message), findsOneWidget, reason: message);
    }
    expect(backend.sent('signup'), isEmpty);
  });

  testWidgets('an address that already has an account is reported', (tester) async {
    backend.registeredEmail = 'ayse@example.com';
    await openLogin(tester);
    await fillForm(tester);
    expect(find.textContaining('zaten bir hesap var'), findsOneWidget);
    expect(find.text('Doğrula'), findsNothing);
  });

  testWidgets('a connection problem is reported', (tester) async {
    backend.offline = true;
    await openLogin(tester);
    await fillForm(tester);
    expect(find.textContaining('Bağlantı kurulamadı'), findsOneWidget);
  });

  testWidgets('logging in before confirming continues at the code step', (tester) async {
    await openLogin(tester);
    await tester.enterText(find.widgetWithText(TextField, 'E-posta'), 'ayse@example.com');
    await tester.enterText(find.widgetWithText(TextField, 'Şifre'), 'uzun-sifre');
    await tapText(tester, 'Giriş Yap');
    expect(find.text('Doğrula'), findsOneWidget);
    expect(find.textContaining('ayse@example.com'), findsWidgets);
  });

  testWidgets('resets the password and uses the code only once', (tester) async {
    await openLogin(tester);
    await tester.enterText(find.widgetWithText(TextField, 'E-posta'), 'ayse@example.com');
    await tapText(tester, 'Şifremi unuttum');
    await tapText(tester, 'Kod Gönder');
    expect(backend.sent('recover').single['email'], 'ayse@example.com');

    Future<void> submit(String password) async {
      await tester.enterText(find.widgetWithText(TextField, 'Şifre (en az 8 karakter)'), password);
      await tester.enterText(find.widgetWithText(TextField, 'Şifre (tekrar)'), password);
      await tapText(tester, 'Şifreyi Kaydet');
    }

    await submit('yeni-sifre');
    expect(find.textContaining('kodun tamamını'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, 'Kod'), '000000');
    await submit('yeni-sifre');
    expect(find.text('Kod hatalı veya süresi dolmuş.'), findsOneWidget);
    expect(backend.sent('user'), isEmpty);

    await tester.enterText(find.widgetWithText(TextField, 'Kod'), '123456');
    await submit('eski-sifre');
    expect(find.textContaining('eskisinden farklı'), findsOneWidget);
    expect(find.byType(PatientSelectionScreen, skipOffstage: false), findsOneWidget);

    await submit('yeni-sifre');
    expect(backend.sent('verify'), hasLength(2));
    expect(backend.sent('verify').last['type'], 'recovery');
    expect(backend.sent('user').last['password'], 'yeni-sifre');
    expect(find.byType(PasswordResetScreen), findsNothing);
    expect(find.text('ayse@example.com hesabının şifresi değiştirildi.'), findsOneWidget);
    expect(find.textContaining('doktorunuza danışın'), findsOneWidget);
    expect(find.byType(PatientSelectionScreen), findsOneWidget);
  });

  testWidgets('deletes the account after a password check and can restore it', (tester) async {
    Future<void> login() async {
      await tester.enterText(find.widgetWithText(TextField, 'E-posta'), 'ayse@example.com');
      await tester.enterText(find.widgetWithText(TextField, 'Şifre'), 'dogru-sifre');
      await tapText(tester, 'Giriş Yap');
    }

    await openLogin(tester);
    await login();
    expect(find.byType(PatientSelectionScreen), findsOneWidget);

    await tester.tap(find.byTooltip('Hesabım'));
    await tester.pumpAndSettle();
    expect(find.text('ayse@example.com'), findsOneWidget);
    await tapText(tester, 'Hesabı Sil');
    expect(find.textContaining('30 gün sonra kalıcı'), findsOneWidget);

    await tapText(tester, 'Hesabımı Sil');
    expect(find.textContaining('şifrenizi girin'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, 'Şifreniz'), 'yanlis-sifre');
    await tapText(tester, 'Hesabımı Sil');
    expect(find.textContaining('şifre hatalı'), findsOneWidget);
    expect(backend.sent('request_account_deletion'), isEmpty);

    await tester.enterText(find.widgetWithText(TextField, 'Şifreniz'), 'dogru-sifre');
    await tapText(tester, 'Hesabımı Sil');
    expect(find.textContaining('22.01.2027'), findsOneWidget);
    expect(Supabase.instance.client.auth.currentSession, isNull);
    await tapText(tester, 'Tamam');
    expect(find.byType(LoginScreen), findsOneWidget);

    await login();
    expect(find.byType(PatientSelectionScreen), findsNothing);
    expect(find.textContaining('22.01.2027'), findsOneWidget);
    await tapText(tester, 'Hesabımı Geri Al');
    expect(find.byType(PatientSelectionScreen), findsOneWidget);
    expect(backend.deletionRequestedAt, isNull);
  });
}
