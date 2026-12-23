import 'package:flutter/material.dart';

import '../config/birth_date.dart';
import '../config/request_helpers.dart';
import '../main.dart' show supabase;
import '../models/patient.dart';
import '../widgets/medical_notice.dart';
import 'account_screen.dart';
import 'log_today_screen.dart';
import 'patient_detail_screen.dart';
import 'patient_form_screen.dart';

class PatientSelectionScreen extends StatefulWidget {
  const PatientSelectionScreen({super.key});

  @override
  State<PatientSelectionScreen> createState() => _PatientSelectionScreenState();
}

class _PatientSelectionScreenState extends State<PatientSelectionScreen> {
  List<RemotePatient> _patients = [];
  String? _errorMessage;
  bool _isLoading = true;

  Future<void> _addPatient() async {
    await Navigator.of(context).push(
      MaterialPageRoute<RemotePatient>(builder: (_) => const PatientFormScreen()),
    );
    await _refresh();
  }

  @override
  void initState() {
    super.initState();
    _openOnlyPatient();
  }

  /// With a single patient there is nothing to choose, so go straight to their
  /// day. Only on start: coming back to the list must stay on the list, which
  /// also holds the account, sign-out and add-patient buttons.
  Future<void> _openOnlyPatient() async {
    await _loadPatients();
    // Another screen can be on top, e.g. while choosing a new password.
    if (!mounted || _patients.length != 1 || ModalRoute.of(context)?.isCurrent != true) return;
    await _selectPatient(_patients.single);
  }

  /// Reloads after coming back from another screen, keeping the current list
  /// visible meanwhile and when the reload fails.
  Future<void> _refresh() async {
    if (!mounted) return;
    try {
      final patients = await _fetchPatients();
      if (!mounted) return;
      setState(() {
        _patients = patients;
        _errorMessage = null;
      });
    } catch (error) {
      debugPrint('Hasta listesi yenilenemedi: $error');
    }
  }

  Future<List<RemotePatient>> _fetchPatients() async {
    final rows = await supabase
        .from('patients')
        .select(RemotePatient.columns)
        .order('full_name', ascending: true)
        .timeout(requestTimeout);
    return rows.map(RemotePatient.fromMap).toList();
  }

  Future<void> _loadPatients() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final patients = await _fetchPatients();
      if (mounted) {
        setState(() {
          _patients = patients;
          _isLoading = false;
        });
      }
    } catch (error) {
      debugPrint('Hastalar yüklenemedi: $error');
      if (mounted) {
        setState(() {
          _errorMessage = 'İnternet bağlantınızı kontrol edip yenileyin.';
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _selectPatient(RemotePatient patient) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => LogTodayScreen(selectedPatient: patient)),
    );
    await _refresh();
  }

  Future<void> _showDetails(RemotePatient patient) async {
    await Navigator.of(context).push(
      MaterialPageRoute<RemotePatient>(builder: (_) => PatientDetailScreen(patient: patient)),
    );
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Hasta Seçimi'),
        actions: [
          IconButton(
            tooltip: 'Hasta ekle',
            onPressed: _addPatient,
            icon: const Icon(Icons.person_add),
          ),
          IconButton(
            tooltip: 'Yenile',
            onPressed: _loadPatients,
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            tooltip: 'Hesabım',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const AccountScreen()),
            ),
            icon: const Icon(Icons.manage_accounts),
          ),
          IconButton(
            tooltip: 'Çıkış yap',
            onPressed: () => supabase.auth.signOut(),
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      bottomNavigationBar: const MedicalNotice(),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage != null
              ? Center(child: Text('Hastalar yüklenemedi: $_errorMessage'))
              : _patients.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text('Henüz hasta eklemediniz.'),
                          const SizedBox(height: 12),
                          FilledButton.icon(
                            onPressed: _addPatient,
                            icon: const Icon(Icons.person_add),
                            label: const Text('Hasta Ekle'),
                          ),
                        ],
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: _patients.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final patient = _patients[index];
                        return Card(
                          child: ListTile(
                            leading: const CircleAvatar(
                              child: Icon(Icons.person),
                            ),
                            title: Text(
                              patient.fullName,
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                            subtitle: Text(
                              [
                                patient.birthDate == null
                                    ? 'Doğum tarihi belirtilmedi'
                                    : 'Doğum: ${formatBirthDate(patient.birthDate!)}',
                                if (patient.caregiverName != null &&
                                    patient.caregiverName!.isNotEmpty)
                                  'Bakıcı: ${patient.caregiverName}',
                              ].join(' • '),
                            ),
                            trailing: IconButton(
                              tooltip: 'Hasta bilgileri',
                              icon: const Icon(Icons.info_outline),
                              onPressed: () => _showDetails(patient),
                            ),
                            onTap: () => _selectPatient(patient),
                          ),
                        );
                      },
                    ),
    );
  }
}
