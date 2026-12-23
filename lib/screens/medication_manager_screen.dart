import 'package:flutter/material.dart';

import '../config/app_colors.dart';
import '../config/request_helpers.dart';
import '../main.dart' show supabase;
import '../models/medication.dart';
import 'medication_form_screen.dart';

/// Lists a patient's medications, one card per medicine with all its times,
/// and lets the user add, edit and remove them.
class MedicationManagerScreen extends StatefulWidget {
  final String patientId;

  const MedicationManagerScreen({super.key, required this.patientId});

  @override
  State<MedicationManagerScreen> createState() => _MedicationManagerScreenState();
}

class _MedicationManagerScreenState extends State<MedicationManagerScreen> {
  List<Medication> _medications = [];
  bool _isLoading = true;
  bool _loadFailed = false;
  bool _isDeleting = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final rows = await supabase
          .from('medications')
          .select('id, name, dosage, scheduled_time, meal_timing')
          .eq('patient_id', widget.patientId)
          .eq('is_active', true)
          .order('scheduled_time', ascending: true)
          .timeout(requestTimeout);
      if (!mounted) return;
      setState(() {
        _medications = rows.map(Medication.fromMap).toList();
        _isLoading = false;
        _loadFailed = false;
      });
    } catch (error) {
      debugPrint('İlaç listesi yüklenemedi: $error');
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadFailed = true;
      });
    }
  }

  void _retry() {
    setState(() => _isLoading = true);
    _load();
  }

  Future<void> _openForm([List<Medication> editing = const []]) async {
    final saved = await Navigator.of(context).push(
      MaterialPageRoute<bool>(
        builder: (_) => MedicationFormScreen(
          patientId: widget.patientId,
          existing: _medications,
          editing: editing,
        ),
      ),
    );
    if (saved == true && mounted) await _load();
  }

  Future<void> _delete(List<Medication> doses) async {
    final times = doses.map((dose) => dose.plannedTime).join(', ');
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('İlaç silinsin mi?'),
        content: Text(
          '${doses.first.name} ${doses.first.dosage} ($times) artık listede görünmeyecek. '
          'Geçmiş kayıtları korunur.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Vazgeç'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Sil', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final ids = [for (final dose in doses) dose.id];
    setState(() => _isDeleting = true);
    try {
      // Deactivate rather than delete: deleting the row would also delete its
      // medication_logs history.
      await supabase
          .from('medications')
          .update({'is_active': false})
          .inFilter('id', ids)
          .timeout(requestTimeout);
      if (mounted) setState(() => _medications.removeWhere((m) => ids.contains(m.id)));
    } catch (error) {
      debugPrint('İlaç silinemedi: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('İlaç silinemedi. Lütfen tekrar deneyin.')),
        );
      }
    }
    if (mounted) setState(() => _isDeleting = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('İlaçlar')),
      floatingActionButton: _isLoading || _loadFailed
          ? null
          : FloatingActionButton.extended(
              onPressed: _openForm,
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add),
              label: const Text('İlaç Ekle'),
            ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _loadFailed
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('İlaçlar yüklenemedi. İnternet bağlantınızı kontrol edin.'),
                      TextButton(onPressed: _retry, child: const Text('Tekrar dene')),
                    ],
                  ),
                )
              : _medications.isEmpty
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(32),
                        child: Text(
                          'Henüz ilaç eklemediniz.\nSağ alttaki düğmeyle ilk ilacı ekleyin.',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    )
                  : _buildList(),
    );
  }

  Widget _buildList() {
    final groups = <String, List<Medication>>{};
    for (final medication in _medications) {
      groups.putIfAbsent('${medication.groupKey}|${medication.mealTiming}', () => []).add(medication);
    }
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: ListView(
          // Room for the add button below the last card.
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
          children: [for (final doses in groups.values) _buildCard(doses)],
        ),
      ),
    );
  }

  Widget _buildCard(List<Medication> doses) {
    final first = doses.first;
    return Card(
      color: Colors.white,
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        child: Row(
          children: [
            const Icon(Icons.medication, color: Color(0xFF4C8C6B), size: 32),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    first.name,
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                  ),
                  Text([first.dosage, ?first.mealTimingLabel].join(' · ')),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      for (final dose in doses)
                        Chip(
                          avatar: const Icon(Icons.schedule, size: 18),
                          label: Text(dose.plannedTime),
                          // With a single time left, the bin removes it.
                          onDeleted:
                              doses.length == 1 || _isDeleting ? null : () => _delete([dose]),
                          deleteButtonTooltipMessage: '${dose.plannedTime} saatini sil',
                        ),
                    ],
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: '${first.name} ilacını düzenle',
              icon: const Icon(Icons.edit_outlined, color: AppColors.primary),
              onPressed: _isDeleting ? null : () => _openForm(doses),
            ),
            IconButton(
              tooltip: '${first.name} ilacını sil',
              icon: const Icon(Icons.delete_outline, color: Colors.red),
              onPressed: _isDeleting ? null : () => _delete(doses),
            ),
          ],
        ),
      ),
    );
  }
}
