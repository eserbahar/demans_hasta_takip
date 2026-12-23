import 'package:flutter/material.dart';

import '../config/birth_date.dart';
import '../config/request_helpers.dart';
import '../main.dart' show supabase;

const commonConditions = [
  'Alzheimer',
  'Vasküler demans',
  'Lewy cisimcikli demans',
  'Parkinson',
  'Hipertansiyon',
  'Diyabet',
  'Kalp hastalığı',
  'İnme geçmişi',
];

/// Adds a patient. Pops with `true` once the patient is saved.
class PatientFormScreen extends StatefulWidget {
  const PatientFormScreen({super.key});

  @override
  State<PatientFormScreen> createState() => _PatientFormScreenState();
}

class _PatientFormScreenState extends State<PatientFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _birthDateController = TextEditingController();
  final _otherConditionsController = TextEditingController();
  final _emergencyNameController = TextEditingController();
  final _emergencyPhoneController = TextEditingController();
  final _caregiverController = TextEditingController(
    text: supabase.auth.currentUser?.userMetadata?['full_name'] as String? ?? '',
  );
  final _notesController = TextEditingController();
  final _conditions = <String>{};
  bool _isDirty = false;
  bool _isSaving = false;
  String? _errorMessage;

  /// Set once the patient row exists, so that a retry after a lost connection
  /// finishes the same patient instead of adding a second one.
  String? _savedPatientId;

  @override
  void dispose() {
    for (final controller in [
      _nameController,
      _birthDateController,
      _otherConditionsController,
      _emergencyNameController,
      _emergencyPhoneController,
      _caregiverController,
      _notesController,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _onFormChanged() {
    if (_isDirty && _errorMessage == null) return;
    setState(() {
      _isDirty = true;
      _errorMessage = null;
    });
  }

  String? _textOrNull(TextEditingController controller) {
    final text = controller.text.trim();
    return text.isEmpty ? null : text;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) {
      setState(() => _errorMessage = 'Lütfen işaretli alanları düzeltin.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });
    try {
      final userId = supabase.auth.currentUser!.id;
      final profile = await supabase
          .from('profiles')
          .select('role')
          .eq('id', userId)
          .single()
          .timeout(requestTimeout);
      final patientId = _savedPatientId ??= await _insertPatient(userId);
      await supabase.from('patient_access').insert({
        'patient_id': patientId,
        'user_id': userId,
        'role': profile['role'],
        'granted_by': userId,
      }).timeout(requestTimeout);
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      debugPrint('Hasta kaydedilemedi: $error');
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _errorMessage = saveErrorMessage(error);
      });
    }
  }

  Future<String> _insertPatient(String userId) async {
    final birthDate = parseBirthDate(_birthDateController.text);
    final otherConditions = _otherConditionsController.text
        .split(',')
        .map((condition) => condition.trim())
        .where((condition) => condition.isNotEmpty);
    final emergencyContact = [
      _textOrNull(_emergencyNameController),
      _textOrNull(_emergencyPhoneController),
    ].nonNulls.join(', ');
    final patient = await supabase
        .from('patients')
        .insert({
          'full_name': _nameController.text.trim(),
          'birth_date': birthDate?.toIso8601String().split('T').first,
          'medical_conditions': {
            ...commonConditions.where(_conditions.contains),
            ...otherConditions,
          }.toList(),
          'emergency_contact': emergencyContact.isEmpty ? null : emergencyContact,
          'caregiver_name': _textOrNull(_caregiverController),
          'notes': _textOrNull(_notesController),
          'created_by': userId,
        })
        .select('id')
        .single()
        .timeout(requestTimeout);
    return patient['id'] as String;
  }

  Future<void> _confirmLeave() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Kaydetmeden çıkılsın mı?'),
        content: const Text('Girdiğiniz bilgiler silinecek.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Düzenlemeye devam et'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Çık', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (leave == true && mounted) Navigator.of(context).pop(_savedPatientId != null);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope<bool>(
      canPop: !_isDirty && !_isSaving,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_isSaving) _confirmLeave();
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Hasta Ekle')),
        body: Form(
          key: _formKey,
          onChanged: _onFormChanged,
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: SingleChildScrollView(
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: _buildSections(),
                ),
              ),
            ),
          ),
        ),
        bottomNavigationBar: _buildSaveBar(),
      ),
    );
  }

  List<Widget> _buildSections() {
    final birthDate = parseBirthDate(_birthDateController.text);
    return [
      _section('Kişisel bilgiler', [
        _field(
          _nameController,
          'Ad soyad *',
          capitalization: TextCapitalization.words,
          validator: (text) => text.isEmpty ? 'Ad soyad zorunludur.' : null,
        ),
        _field(
          _birthDateController,
          'Doğum tarihi',
          hint: 'GG.AA.YYYY',
          helper: birthDate == null ? null : '${ageOn(DateTime.now(), birthDate)} yaşında',
          keyboardType: TextInputType.number,
          birthDate: true,
          validator: (text) => text.isEmpty || birthDate != null
              ? null
              : 'Geçerli bir tarih girin, örneğin 14.05.1948.',
        ),
      ]),
      _section('Rahatsızlıklar', [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final condition in commonConditions)
              FilterChip(
                label: Text(condition),
                selected: _conditions.contains(condition),
                onSelected: _isSaving
                    ? null
                    : (selected) => setState(() {
                          _isDirty = true;
                          selected ? _conditions.add(condition) : _conditions.remove(condition);
                        }),
              ),
          ],
        ),
        _field(
          _otherConditionsController,
          'Diğer rahatsızlıklar',
          helper: 'Birden fazlaysa virgülle ayırın',
          capitalization: TextCapitalization.sentences,
        ),
      ]),
      _section('Acil durumda aranacak kişi', [
        _field(
          _emergencyNameController,
          'Ad soyad',
          capitalization: TextCapitalization.words,
        ),
        _field(
          _emergencyPhoneController,
          'Telefon',
          keyboardType: TextInputType.phone,
          validator: (text) {
            final digits = text.replaceAll(RegExp(r'\D'), '').length;
            if (text.isEmpty) {
              return _emergencyNameController.text.trim().isEmpty
                  ? null
                  : 'Bu kişinin telefonunu girin.';
            }
            return digits < 7 || digits > 15 ? 'Geçerli bir telefon numarası girin.' : null;
          },
        ),
      ]),
      _section('Bakım', [
        _field(
          _caregiverController,
          'Bakıcı adı',
          capitalization: TextCapitalization.words,
        ),
        _field(
          _notesController,
          'Notlar',
          hint: 'Alerjiler, alışkanlıklar, dikkat edilecekler',
          capitalization: TextCapitalization.sentences,
          maxLines: 4,
        ),
      ]),
    ];
  }

  Widget _section(String title, List<Widget> children) {
    return Card(
      color: Colors.white,
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            for (final child in children)
              Padding(padding: const EdgeInsets.only(top: 12), child: child),
          ],
        ),
      ),
    );
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    String? hint,
    String? helper,
    TextInputType? keyboardType,
    TextCapitalization capitalization = TextCapitalization.none,
    bool birthDate = false,
    int maxLines = 1,
    String? Function(String text)? validator,
  }) {
    return TextFormField(
      controller: controller,
      enabled: !_isSaving,
      keyboardType: keyboardType,
      textCapitalization: capitalization,
      textInputAction: maxLines == 1 ? TextInputAction.next : null,
      maxLines: maxLines,
      inputFormatters: birthDate ? [BirthDateFormatter()] : null,
      // The age below the birth date follows what is typed.
      onChanged: birthDate ? (_) => setState(() {}) : null,
      // Errors appear on saving and disappear as soon as they are fixed.
      autovalidateMode: AutovalidateMode.onUserInteractionIfError,
      validator: validator == null ? null : (value) => validator((value ?? '').trim()),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        helperText: helper,
        alignLabelWithHint: maxLines > 1,
        border: const OutlineInputBorder(),
      ),
    );
  }

  Widget _buildSaveBar() {
    // Keeps the button above the keyboard.
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_errorMessage != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(_errorMessage!, style: const TextStyle(color: Colors.red)),
                    ),
                  FilledButton(
                    onPressed: _isSaving ? null : _save,
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                    child: _isSaving
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Hastayı Kaydet'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
