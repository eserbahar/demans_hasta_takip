import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config/auth_errors.dart';
import '../config/request_helpers.dart';
import '../main.dart' show privacyPolicyUrl, supabase;

const minPasswordLength = 8;

/// Creates an account in two steps: the form, then the code sent by email.
/// Pass [pendingEmail] to continue at the code step for an account that was
/// created earlier but never confirmed.
class SignUpScreen extends StatefulWidget {
  final String? pendingEmail;

  const SignUpScreen({super.key, this.pendingEmail});

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _repeatController = TextEditingController();
  final _codeController = TextEditingController();
  late String? _pendingEmail = widget.pendingEmail;
  bool _accepted = false;
  bool _isBusy = false;
  String? _errorMessage;
  String? _infoMessage;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _repeatController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  String? _validateForm() {
    if (_nameController.text.trim().isEmpty) return 'Adınızı girin.';
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(_emailController.text.trim())) {
      return 'Geçerli bir e-posta adresi girin.';
    }
    if (_passwordController.text.length < minPasswordLength) {
      return 'Şifre en az $minPasswordLength karakter olmalı.';
    }
    if (_passwordController.text != _repeatController.text) return 'Şifreler aynı değil.';
    if (!_accepted) return 'Devam etmek için onay kutusunu işaretleyin.';
    return null;
  }

  /// Runs [action] with the buttons locked and shows its error, if any.
  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _isBusy = true;
      _errorMessage = null;
      _infoMessage = null;
    });
    try {
      await action();
    } catch (error) {
      debugPrint('Kayıt işlemi başarısız: $error');
      if (mounted) setState(() => _errorMessage = authErrorMessage(error));
    }
    if (mounted) setState(() => _isBusy = false);
  }

  /// The session exists now, so AuthGate underneath already shows the patients.
  void _finish() {
    if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
  }

  Future<void> _signUp() async {
    final validationError = _validateForm();
    if (validationError != null) {
      setState(() => _errorMessage = validationError);
      return;
    }
    final email = _emailController.text.trim();
    await _run(() async {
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
          _errorMessage = alreadyRegisteredMessage;
        } else {
          _pendingEmail = email;
        }
      });
    });
  }

  Future<void> _verifyCode() async {
    final code = _codeController.text.trim();
    if (code.length < 6) {
      setState(() => _errorMessage = 'E-postadaki kodun tamamını girin.');
      return;
    }
    await _run(() async {
      await supabase.auth
          .verifyOTP(type: OtpType.signup, email: _pendingEmail, token: code)
          .timeout(requestTimeout);
      _finish();
    });
  }

  Future<void> _resendCode() {
    return _run(() async {
      await supabase.auth
          .resend(type: OtpType.signup, email: _pendingEmail)
          .timeout(requestTimeout);
      if (mounted) setState(() => _infoMessage = 'Yeni kod gönderildi.');
    });
  }

  @override
  Widget build(BuildContext context) {
    final isCodeStep = _pendingEmail != null;
    return Scaffold(
      appBar: AppBar(title: Text(isCodeStep ? 'E-postanızı Doğrulayın' : 'Hesap Oluştur')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: AutofillGroup(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: isCodeStep ? _buildCodeStep() : _buildForm(),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _buildForm() {
    return [
      _field(_nameController, 'Ad Soyad', hints: const [AutofillHints.name]),
      _field(
        _emailController,
        'E-posta',
        hints: const [AutofillHints.email],
        keyboardType: TextInputType.emailAddress,
      ),
      _field(
        _passwordController,
        'Şifre (en az $minPasswordLength karakter)',
        hints: const [AutofillHints.newPassword],
        obscure: true,
      ),
      _field(
        _repeatController,
        'Şifre (tekrar)',
        hints: const [AutofillHints.newPassword],
        obscure: true,
      ),
      CheckboxListTile(
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.leading,
        value: _accepted,
        onChanged: _isBusy ? null : (value) => setState(() => _accepted = value ?? false),
        title: const Text(
          'Gizlilik Politikası\'nı okudum. Girdiğim sağlık verilerinin kaydedilmesini kabul '
          'ediyorum ve hasta bilgilerini kaydetme iznim var.',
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
      ..._buildMessages(),
      const SizedBox(height: 12),
      _submitButton('Hesap Oluştur', _signUp),
    ];
  }

  List<Widget> _buildCodeStep() {
    return [
      Text(
        '$_pendingEmail adresine gönderilen kodu girin. '
        'E-postayı görmüyorsanız istenmeyen posta klasörüne bakın.',
      ),
      const SizedBox(height: 20),
      TextField(
        controller: _codeController,
        keyboardType: TextInputType.number,
        autofillHints: const [AutofillHints.oneTimeCode],
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(10),
        ],
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 24, letterSpacing: 6),
        onSubmitted: (_) => _isBusy ? null : _verifyCode(),
        decoration: const InputDecoration(labelText: 'Kod', border: OutlineInputBorder()),
      ),
      ..._buildMessages(),
      const SizedBox(height: 20),
      _submitButton('Doğrula', _verifyCode),
      const SizedBox(height: 8),
      TextButton(
        onPressed: _isBusy ? null : _resendCode,
        child: const Text('Kodu tekrar gönder'),
      ),
    ];
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    required List<String> hints,
    TextInputType? keyboardType,
    bool obscure = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: controller,
        keyboardType: keyboardType,
        obscureText: obscure,
        autofillHints: hints,
        textInputAction: TextInputAction.next,
        decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
      ),
    );
  }

  List<Widget> _buildMessages() {
    return [
      if (_errorMessage != null)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Text(_errorMessage!, style: const TextStyle(color: Colors.red)),
        ),
      if (_infoMessage != null)
        Padding(padding: const EdgeInsets.only(top: 12), child: Text(_infoMessage!)),
    ];
  }

  Widget _submitButton(String label, Future<void> Function() onPressed) {
    return ElevatedButton(
      onPressed: _isBusy ? null : onPressed,
      child: _isBusy
          ? const SizedBox(
              height: 20,
              width: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Text(label),
    );
  }
}
