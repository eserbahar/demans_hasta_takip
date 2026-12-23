import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config/auth_errors.dart';
import '../config/request_helpers.dart';
import '../main.dart' show privacyPolicyUrl, supabase;
import '../widgets/auth_form.dart';
import '../widgets/form_fields.dart';

/// Creates an account in two steps: the form, then the code sent by email.
/// Pass [pendingEmail] to continue at the code step for an account that was
/// created earlier but never confirmed.
class SignUpScreen extends StatefulWidget {
  final String? pendingEmail;

  const SignUpScreen({super.key, this.pendingEmail});

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> with AuthFormState<SignUpScreen> {
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _repeatController = TextEditingController();
  final _codeController = TextEditingController();
  late String? _pendingEmail = widget.pendingEmail;
  bool _accepted = false;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _repeatController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  /// The first problem and the field it belongs to.
  (String, TextEditingController?)? _validateForm() {
    if (_nameController.text.trim().isEmpty) return ('Adınızı girin.', _nameController);
    if (!isValidEmail(_emailController.text.trim())) {
      return ('Geçerli bir e-posta adresi girin.', _emailController);
    }
    final password = _passwordController.text;
    final passwordError = newPasswordError(password, _repeatController.text);
    if (passwordError != null) {
      return (
        passwordError,
        password.length < minPasswordLength ? _passwordController : _repeatController,
      );
    }
    if (!_accepted) return ('Devam etmek için onay kutusunu işaretleyin.', null);
    return null;
  }

  /// The session exists now, so AuthGate underneath already shows the patients.
  void _finish() {
    if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
  }

  Future<void> _signUp() async {
    final validationError = _validateForm();
    if (validationError != null) {
      showError(validationError.$1, validationError.$2);
      return;
    }
    final email = _emailController.text.trim();
    await run(() async {
      final response = await supabase.auth.signUp(
        email: email,
        password: _passwordController.text,
        data: {
          'full_name': _nameController.text.trim(),
          'privacy_accepted_at': DateTime.now().toUtc().toIso8601String(),
        },
      ).timeout(requestTimeout);
      if (!mounted) return;
      if (response.session != null) return _finish();
      // For an address that is already registered, Supabase answers with a
      // placeholder user without identities and sends no email.
      final alreadyRegistered = response.user?.identities?.isEmpty ?? false;
      setState(() {
        if (alreadyRegistered) {
          errorMessage = alreadyRegisteredMessage;
        } else {
          _pendingEmail = email;
        }
      });
    });
  }

  Future<void> _verifyCode() async {
    final code = _codeController.text.trim();
    if (code.length < 6) {
      showError('E-postadaki kodun tamamını girin.');
      return;
    }
    await run(() async {
      await supabase.auth
          .verifyOTP(type: OtpType.signup, email: _pendingEmail, token: code)
          .timeout(requestTimeout);
      _finish();
    });
  }

  Future<void> _resendCode() {
    return run(() async {
      await supabase.auth
          .resend(type: OtpType.signup, email: _pendingEmail)
          .timeout(requestTimeout);
      if (mounted) setState(() => infoMessage = 'Yeni kod gönderildi.');
    });
  }

  @override
  Widget build(BuildContext context) {
    final isCodeStep = _pendingEmail != null;
    return buildAuthScaffold(
      title: isCodeStep ? 'E-postanızı Doğrulayın' : 'Hesap Oluştur',
      children: isCodeStep ? _buildCodeStep() : _buildForm(),
    );
  }

  List<Widget> _buildForm() {
    return [
      const Padding(padding: EdgeInsets.only(bottom: 16), child: RequiredNote()),
      buildTextField(_nameController, 'Ad Soyad', hint: AutofillHints.name, isRequired: true),
      buildTextField(
        _emailController,
        'E-posta',
        hint: AutofillHints.email,
        keyboardType: TextInputType.emailAddress,
        isRequired: true,
      ),
      ...buildNewPasswordFields(_passwordController, _repeatController, isRequired: true),
      CheckboxListTile(
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.leading,
        value: _accepted,
        onChanged: isBusy ? null : (value) => setState(() => _accepted = value ?? false),
        title: const FieldLabel(
          'Gizlilik Politikası\'nı okudum. Girdiğim sağlık verilerinin kaydedilmesini kabul '
          'ediyorum ve hasta bilgilerini kaydetme iznim var.',
          isRequired: true,
          style: TextStyle(fontSize: 13),
        ),
      ),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton(
          onPressed: () => launchUrl(
            Uri.parse(privacyPolicyUrl),
            mode: LaunchMode.externalApplication,
          ),
          child: const Text('Gizlilik Politikası\'nı oku'),
        ),
      ),
      ...buildMessages(),
      const SizedBox(height: 12),
      buildSubmitButton('Hesap Oluştur', _signUp),
    ];
  }

  List<Widget> _buildCodeStep() {
    return [
      Text(
        '$_pendingEmail adresine gönderilen kodu girin. '
        'E-postayı görmüyorsanız istenmeyen posta klasörüne bakın.',
      ),
      const SizedBox(height: 20),
      buildCodeField(_codeController),
      ...buildMessages(),
      const SizedBox(height: 20),
      buildSubmitButton('Doğrula', _verifyCode),
      const SizedBox(height: 8),
      TextButton(
        onPressed: isBusy ? null : _resendCode,
        child: const Text('Kodu tekrar gönder'),
      ),
    ];
  }
}
