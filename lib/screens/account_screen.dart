import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config/request_helpers.dart';
import '../main.dart' show privacyPolicyUrl, supabase;
import '../widgets/auth_form.dart';
import '../widgets/medical_notice.dart';
import 'account_status_gate.dart' show formatDate;

/// The signed-in user's account, with the way to delete it.
class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Hesabım')),
      bottomNavigationBar: const MedicalNotice(),
      body: ListView(
        children: [
          ListTile(
            leading: const Icon(Icons.person),
            title: const Text('E-posta'),
            subtitle: Text(supabase.auth.currentUser?.email ?? ''),
          ),
          ListTile(
            leading: const Icon(Icons.privacy_tip_outlined),
            title: const Text('Gizlilik Politikası'),
            onTap: () => launchUrl(
              Uri.parse(privacyPolicyUrl),
              mode: LaunchMode.externalApplication,
            ),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.delete_forever, color: Colors.red),
            title: const Text('Hesabı Sil', style: TextStyle(color: Colors.red)),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const DeleteAccountScreen()),
            ),
          ),
        ],
      ),
    );
  }
}

class DeleteAccountScreen extends StatefulWidget {
  const DeleteAccountScreen({super.key});

  @override
  State<DeleteAccountScreen> createState() => _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends State<DeleteAccountScreen>
    with AuthFormState<DeleteAccountScreen> {
  final _passwordController = TextEditingController();
  DateTime? _deletionDate;

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _deleteAccount() async {
    if (_passwordController.text.isEmpty) {
      showError('Onaylamak için şifrenizi girin.', _passwordController);
      return;
    }
    await run(() async {
      await supabase.auth
          .signInWithPassword(
            email: supabase.auth.currentUser?.email,
            password: _passwordController.text,
          )
          .timeout(requestTimeout);
      final date =
          await supabase.rpc<String>('request_account_deletion').timeout(requestTimeout);
      // The account is locked from here on; signing out is only a courtesy.
      try {
        await supabase.auth.signOut(scope: SignOutScope.global).timeout(requestTimeout);
      } catch (error) {
        debugPrint('Oturumlar kapatılamadı: $error');
      }
      if (mounted) setState(() => _deletionDate = DateTime.parse(date).toLocal());
    });
  }

  @override
  Widget build(BuildContext context) {
    final deletionDate = _deletionDate;
    if (deletionDate != null) {
      return PopScope(
        canPop: false,
        child: buildAuthScaffold(
          title: 'Hesabınız Kapatıldı',
          showBackButton: false,
          children: [
            Text(
              'Hesabınız ve tüm kayıtları ${formatDate(deletionDate)} tarihinden sonra '
              'kalıcı olarak silinecek. Fikrinizi değiştirirseniz bu tarihe kadar giriş yapıp '
              'hesabınızı geri alabilirsiniz.',
            ),
            const SizedBox(height: 20),
            buildSubmitButton('Tamam', () async {
              Navigator.of(context).popUntil((route) => route.isFirst);
            }),
          ],
        ),
      );
    }
    return buildAuthScaffold(
      title: 'Hesabı Sil',
      children: [
        const Text(
          'Hesabınız hemen kapatılır ve 30 gün sonra kalıcı olarak silinir. '
          'Bu süre içinde giriş yaparak hesabınızı geri alabilirsiniz.\n\n'
          'Silinecekler:\n'
          '• Hesap bilgileriniz\n'
          '• Eklediğiniz tüm hastalar\n'
          '• Bu hastaların ilaç, ölçüm ve günlük bakım kayıtları',
        ),
        const SizedBox(height: 20),
        buildTextField(
          _passwordController,
          'Şifreniz',
          hint: AutofillHints.password,
          obscure: true,
        ),
        ...buildMessages(),
        const SizedBox(height: 12),
        buildSubmitButton('Hesabımı Sil', _deleteAccount, color: Colors.red),
      ],
    );
  }
}
