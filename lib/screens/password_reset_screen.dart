import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/request_helpers.dart';
import '../main.dart' show supabase;
import '../widgets/auth_form.dart';

/// Sets a new password in two steps: request a code by email, then enter the
/// code together with the new password.
class PasswordResetScreen extends StatefulWidget {
  final String initialEmail;

  const PasswordResetScreen({super.key, this.initialEmail = ''});

  @override
  State<PasswordResetScreen> createState() => _PasswordResetScreenState();
}

class _PasswordResetScreenState extends State<PasswordResetScreen>
    with AuthFormState<PasswordResetScreen> {
  late final _emailController = TextEditingController(text: widget.initialEmail);
  final _codeController = TextEditingController();
  final _passwordController = TextEditingController();
  final _repeatController = TextEditingController();
  String? _codeSentTo;

  /// A code works only once. When it was accepted but the new password was
  /// refused, the next attempt must not send the code again.
  bool _codeAccepted = false;

  @override
  void dispose() {
    _emailController.dispose();
    _codeController.dispose();
    _passwordController.dispose();
    _repeatController.dispose();
    super.dispose();
  }

  Future<void> _sendCode() async {
    final email = _codeSentTo ?? _emailController.text.trim();
    if (!isValidEmail(email)) {
      showError('Geçerli bir e-posta adresi girin.', _emailController);
      return;
    }
    final isResend = _codeSentTo != null;
    await run(() async {
      await supabase.auth.resetPasswordForEmail(email).timeout(requestTimeout);
      if (!mounted) return;
      setState(() {
        _codeSentTo = email;
        if (isResend) infoMessage = 'Yeni kod gönderildi.';
      });
    });
  }

  Future<void> _savePassword() async {
    final code = _codeController.text.trim();
    final password = _passwordController.text;
    final validationError = !_codeAccepted && code.length < 6
        ? 'E-postadaki kodun tamamını girin.'
        : newPasswordError(password, _repeatController.text);
    if (validationError != null) {
      showError(validationError);
      return;
    }
    await run(() async {
      if (!_codeAccepted) {
        await supabase.auth
            .verifyOTP(type: OtpType.recovery, email: _codeSentTo, token: code)
            .timeout(requestTimeout);
        if (mounted) setState(() => _codeAccepted = true);
      }
      await supabase.auth
          .updateUser(UserAttributes(password: password))
          .timeout(requestTimeout);
      try {
        // Whoever knew the old password must not stay signed in elsewhere.
        await supabase.auth.signOut(scope: SignOutScope.others).timeout(requestTimeout);
      } catch (error) {
        debugPrint('Diğer oturumlar kapatılamadı: $error');
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$_codeSentTo hesabının şifresi değiştirildi.')),
      );
      Navigator.of(context).popUntil((route) => route.isFirst);
    });
  }

  @override
  Widget build(BuildContext context) {
    return buildAuthScaffold(
      title: 'Şifre Yenileme',
      children: _codeSentTo == null ? _buildEmailStep() : _buildPasswordStep(),
    );
  }

  List<Widget> _buildEmailStep() {
    return [
      const Text('Hesabınızın e-posta adresini girin. Size şifrenizi yenilemek için bir kod gönderelim.'),
      const SizedBox(height: 20),
      buildTextField(
        _emailController,
        'E-posta',
        hint: AutofillHints.email,
        keyboardType: TextInputType.emailAddress,
      ),
      ...buildMessages(),
      const SizedBox(height: 12),
      buildSubmitButton('Kod Gönder', _sendCode),
    ];
  }

  List<Widget> _buildPasswordStep() {
    return [
      if (_codeAccepted)
        const Text('Kod doğrulandı. Yeni şifrenizi belirleyin.')
      else ...[
        Text(
          '$_codeSentTo adresiyle bir hesap varsa kod gönderildi. '
          'E-postayı görmüyorsanız istenmeyen posta klasörüne bakın.',
        ),
        const SizedBox(height: 20),
        buildCodeField(_codeController),
      ],
      const SizedBox(height: 20),
      ...buildNewPasswordFields(_passwordController, _repeatController),
      ...buildMessages(),
      const SizedBox(height: 12),
      buildSubmitButton('Şifreyi Kaydet', _savePassword),
      if (!_codeAccepted) ...[
        const SizedBox(height: 8),
        TextButton(
          onPressed: isBusy ? null : _sendCode,
          child: const Text('Kodu tekrar gönder'),
        ),
      ],
    ];
  }
}
