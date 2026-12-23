import 'package:flutter/material.dart';

import '../config/request_helpers.dart';
import '../main.dart' show supabase;
import '../models/patient.dart';
import '../widgets/medical_notice.dart';
import 'account_screen.dart';
import 'log_today_screen.dart';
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
    final saved = await Navigator.of(context).push(
      MaterialPageRoute<bool>(builder: (_) => const PatientFormScreen()),
    );
    if (saved == true && mounted) await _loadPatients();
  }

  @override
  void initState() {
    super.initState();
    _loadPatients();
  }

  Future<void> _loadPatients() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final rows = await supabase
          .from('patients')
          .select(
            'id, full_name, birth_date, medical_conditions, emergency_contact, caregiver_name, notes',
          )
          .order('full_name', ascending: true)
          .timeout(requestTimeout);
      if (mounted) {
        setState(() {
          _patients = rows.map((row) => RemotePatient.fromMap(row)).toList();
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

  void _selectPatient(RemotePatient patient) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => LogTodayScreen(selectedPatient: patient),
      ),
    );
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
                                    : 'Doğum: ${patient.birthDate!.day}.${patient.birthDate!.month}.${patient.birthDate!.year}',
                                if (patient.caregiverName != null &&
                                    patient.caregiverName!.isNotEmpty)
                                  'Bakıcı: ${patient.caregiverName}',
                              ].join(' • '),
                            ),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => _selectPatient(patient),
                          ),
                        );
                      },
                    ),
    );
  }
}
