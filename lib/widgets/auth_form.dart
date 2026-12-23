import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../config/auth_errors.dart';
import 'form_fields.dart';

const minPasswordLength = 8;
const newPasswordLabel = 'Şifre (en az $minPasswordLength karakter)';

bool isValidEmail(String email) => RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email);

/// Message for an unusable new password, or `null` when it is fine.
String? newPasswordError(String password, String repeat) {
  if (password.length < minPasswordLength) {
    return 'Şifre en az $minPasswordLength karakter olmalı.';
  }
  return password == repeat ? null : 'Şifreler aynı değil.';
}

/// Busy, error and info state shared by the account screens.
mixin AuthFormState<T extends StatefulWidget> on State<T> {
  bool isBusy = false;
  String? errorMessage;
  String? infoMessage;

  /// The field that [showError] marked, with its message.
  (TextEditingController, String)? _fieldError;

  /// Shows [message] at [field], or above the button when no field is to blame.
  void showError(String message, [TextEditingController? field]) => setState(() {
        _fieldError = field == null ? null : (field, message);
        errorMessage = field == null ? message : null;
      });

  String? _errorOf(TextEditingController field) =>
      _fieldError?.$1 == field ? _fieldError!.$2 : null;

  void _clearError(TextEditingController field) {
    if (_fieldError?.$1 == field) setState(() => _fieldError = null);
  }

  /// Runs [action] with the buttons locked and shows its error, if any.
  Future<void> run(Future<void> Function() action) async {
    setState(() {
      isBusy = true;
      errorMessage = null;
      _fieldError = null;
      infoMessage = null;
    });
    try {
      await action();
    } catch (error) {
      debugPrint('Hesap işlemi başarısız: $error');
      if (mounted) showError(authErrorMessage(error));
    }
    if (mounted) setState(() => isBusy = false);
  }

  Widget buildAuthScaffold({
    required String title,
    required List<Widget> children,
    bool showBackButton = true,
  }) {
    return Scaffold(
      appBar: AppBar(title: Text(title), automaticallyImplyLeading: showBackButton),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: AutofillGroup(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: children,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget buildTextField(
    TextEditingController controller,
    String label, {
    required String hint,
    TextInputType? keyboardType,
    bool obscure = false,
    bool isRequired = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: controller,
        keyboardType: keyboardType,
        obscureText: obscure,
        autofillHints: [hint],
        textInputAction: TextInputAction.next,
        onChanged: (_) => _clearError(controller),
        decoration: InputDecoration(
          label: FieldLabel(label, isRequired: isRequired),
          errorText: _errorOf(controller),
          errorMaxLines: 3,
          border: const OutlineInputBorder(),
        ),
      ),
    );
  }

  List<Widget> buildNewPasswordFields(
    TextEditingController password,
    TextEditingController repeat, {
    bool isRequired = false,
  }) {
    return [
      for (final (controller, label) in [
        (password, newPasswordLabel),
        (repeat, 'Şifre (tekrar)'),
      ])
        buildTextField(
          controller,
          label,
          hint: AutofillHints.newPassword,
          obscure: true,
          isRequired: isRequired,
        ),
    ];
  }

  Widget buildCodeField(TextEditingController controller) {
    return TextField(
      controller: controller,
      keyboardType: TextInputType.number,
      autofillHints: const [AutofillHints.oneTimeCode],
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(10),
      ],
      textAlign: TextAlign.center,
      style: const TextStyle(fontSize: 24, letterSpacing: 6),
      decoration: const InputDecoration(labelText: 'Kod', border: OutlineInputBorder()),
    );
  }

  List<Widget> buildMessages() {
    return [
      if (errorMessage != null)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Text(errorMessage!, style: const TextStyle(color: Colors.red)),
        ),
      if (infoMessage != null)
        Padding(padding: const EdgeInsets.only(top: 12), child: Text(infoMessage!)),
    ];
  }

  Widget buildSubmitButton(String label, Future<void> Function() onPressed, {Color? color}) {
    return ElevatedButton(
      style: color == null ? null : ElevatedButton.styleFrom(foregroundColor: color),
      onPressed: isBusy ? null : onPressed,
      child: isBusy
          ? const SizedBox(
              height: 20,
              width: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Text(label),
    );
  }
}
