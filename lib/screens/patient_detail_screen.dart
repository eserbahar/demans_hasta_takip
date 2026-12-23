import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config/birth_date.dart';
import '../models/patient.dart';
import 'patient_form_screen.dart';

/// Everything known about a patient, with one-tap calling and editing.
/// Pops with the patient as last saved, so callers can refresh what they show.
class PatientDetailScreen extends StatefulWidget {
  final RemotePatient patient;

  const PatientDetailScreen({super.key, required this.patient});

  @override
  State<PatientDetailScreen> createState() => _PatientDetailScreenState();
}

class _PatientDetailScreenState extends State<PatientDetailScreen> {
  late RemotePatient _patient = widget.patient;

  Future<void> _edit() async {
    final updated = await Navigator.of(context).push(
      MaterialPageRoute<RemotePatient>(builder: (_) => PatientFormScreen(patient: _patient)),
    );
    if (updated != null && mounted) setState(() => _patient = updated);
  }

  Future<void> _call(String phone) async {
    final uri = Uri(scheme: 'tel', path: phone.replaceAll(RegExp(r'[^\d+]'), ''));
    var opened = false;
    try {
      opened = await launchUrl(uri);
    } catch (error) {
      debugPrint('Arama başlatılamadı: $error');
    }
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Arama başlatılamadı. Numara: $phone')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final birthDate = _patient.birthDate;
    final bloodType = _patient.bloodType;
    final emergency = _patient.emergencyContactParts;
    return PopScope<RemotePatient>(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(_patient);
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Hasta Bilgileri'),
          actions: [
            IconButton(tooltip: 'Düzenle', icon: const Icon(Icons.edit), onPressed: _edit),
          ],
        ),
        body: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                _card([
                  Text(_patient.fullName, style: Theme.of(context).textTheme.headlineSmall),
                  const SizedBox(height: 12),
                  _row(
                    'Doğum tarihi',
                    birthDate == null
                        ? null
                        : '${formatBirthDate(birthDate)} (${ageOn(DateTime.now(), birthDate)} yaşında)',
                  ),
                  _row('Kan grubu', bloodType == null ? null : bloodTypeLabel(bloodType)),
                ]),
                _card([
                  _title('Acil durumda aranacak kişi'),
                  if (emergency.name.isEmpty && emergency.phone.isEmpty)
                    _missing()
                  else if (emergency.name.isNotEmpty)
                    Text(emergency.name, style: const TextStyle(fontSize: 16)),
                  if (emergency.phone.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: () => _call(emergency.phone),
                      icon: const Icon(Icons.call),
                      label: Text('Ara: ${emergency.phone}'),
                      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                    ),
                  ],
                ]),
                _card([
                  _title('Rahatsızlıklar'),
                  if (_patient.medicalConditions.isEmpty)
                    _missing()
                  else
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final condition in _patient.medicalConditions)
                          Chip(label: Text(condition)),
                      ],
                    ),
                ]),
                _card([
                  _title('Bakım'),
                  _row('Bakıcı', _patient.caregiverName),
                  _row('Notlar', _patient.notes),
                ]),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _card(List<Widget> children) {
    return Card(
      color: Colors.white,
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
      ),
    );
  }

  Widget _title(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(text, style: Theme.of(context).textTheme.titleMedium),
    );
  }

  Widget _row(String label, String? value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 110, child: Text(label)),
          Expanded(
            child: value == null || value.isEmpty
                ? _missing()
                : Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }

  Widget _missing() => const Text('Belirtilmedi', style: TextStyle(color: Color(0xFF6F695F)));
}
