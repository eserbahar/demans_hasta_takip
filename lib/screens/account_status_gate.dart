import 'package:flutter/material.dart';

import '../config/request_helpers.dart';
import '../main.dart' show supabase;
import '../widgets/auth_form.dart';
import 'patient_selection_screen.dart';

const accountDeletionPeriod = Duration(days: 30);

String formatDate(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year}';

/// Shown for a signed-in user: the patient list, or the recovery screen when
/// the account is waiting to be deleted. Create it with a key per user.
class AccountStatusGate extends StatefulWidget {
  const AccountStatusGate({super.key});

  @override
  State<AccountStatusGate> createState() => _AccountStatusGateState();
}

class _AccountStatusGateState extends State<AccountStatusGate>
    with AuthFormState<AccountStatusGate> {
  bool _isLoading = true;
  DateTime? _deletionRequestedAt;

  @override
  void initState() {
    super.initState();
    _loadStatus();
  }

  Future<void> _loadStatus() async {
    DateTime? requestedAt;
    try {
      final rows = await supabase
          .from('profiles')
          .select('deletion_requested_at')
          .eq('id', supabase.auth.currentUser!.id)
          .timeout(requestTimeout);
      final value = rows.firstOrNull?['deletion_requested_at'] as String?;
      if (value != null) requestedAt = DateTime.parse(value).toLocal();
    } catch (error) {
      // The patient list reports connection problems itself, and the database
      // hides all data of a locked account regardless of what is shown here.
      debugPrint('Hesap durumu yüklenemedi: $error');
    }
    if (!mounted) return;
    setState(() {
      _deletionRequestedAt = requestedAt;
      _isLoading = false;
    });
  }

  Future<void> _restoreAccount() {
    return run(() async {
      await supabase.rpc<void>('cancel_account_deletion').timeout(requestTimeout);
      if (mounted) setState(() => _deletionRequestedAt = null);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final requestedAt = _deletionRequestedAt;
    if (requestedAt == null) return const PatientSelectionScreen();
    return buildAuthScaffold(
      title: 'Hesabınız Silinecek',
      children: [
        Text(
          'Bu hesap ve tüm kayıtları ${formatDate(requestedAt.add(accountDeletionPeriod))} '
          'tarihinden sonra kalıcı olarak silinecek. O zamana kadar hesabınızı geri alabilirsiniz.',
        ),
        ...buildMessages(),
        const SizedBox(height: 20),
        buildSubmitButton('Hesabımı Geri Al', _restoreAccount),
        const SizedBox(height: 8),
        TextButton(
          onPressed: isBusy ? null : () => supabase.auth.signOut(),
          child: const Text('Çıkış Yap'),
        ),
      ],
    );
  }
}
