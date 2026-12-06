import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../services/notification_service.dart';
import '../../../../services/theme_notifier.dart';

class AddPolicyPage extends StatefulWidget {
  final Map<dynamic, dynamic>? policy;

  const AddPolicyPage({super.key, this.policy});

  @override
  State<AddPolicyPage> createState() => _AddPolicyPageState();
}

class _AddPolicyPageState extends State<AddPolicyPage> {
  final _formKey = GlobalKey<FormState>();

  final _nameController = TextEditingController();
  final _policyNumberController = TextEditingController();
  late QuillController _descriptionQuillController;
  final _targetAudienceController = TextEditingController();
  final _priceController = TextEditingController();

  // Eligibility
  final _minPrincipalAgeController = TextEditingController(text: '18');
  final _maxPrincipalAgeController = TextEditingController(text: '65');
  final _maxChildAgeController = TextEditingController(text: '25');
  final _maxParentAgeController = TextEditingController(text: '85');
  final _minGroupSizeController = TextEditingController(text: '1');

  // Selection States
  String _selectedCategory = 'individual';
  String _selectedMembership = 'Individual';
  String _selectedResidency = 'Resident';
  bool _allowDependents = true;
  bool _requiresMedical = false;
  bool _isSaving = false;
  XFile? _coverImage;
  String? _existingImageUrl;

  final List<String> _availableFeatures = [
    'Inpatient',
    'Outpatient',
    'Maternity',
    'Dental',
    'Optical',
    'Last Expense',
    'Chronic Conditions',
    'Wellness Checks',
  ];
  List<String> _selectedFeatures = [];
  bool _isActive = true;

  final List<Map<String, String>> _categories = [
    {'label': 'Individual', 'value': 'individual'},
    {'label': 'Corporate', 'value': 'corporate'},
  ];

  final List<String> _availableDocuments = [
    'National ID',
    'KRA PIN',
    'Birth Certificate',
    'Marriage Certificate',
    'NHIF Card',
  ];
  List<String> _selectedDocuments = [];

  @override
  void initState() {
    super.initState();
    _descriptionQuillController = QuillController.basic();
    if (widget.policy != null) {
      final p = widget.policy!;
      _nameController.text = widget.policy!['name']?.toString() ?? '';
      _policyNumberController.text = p['policyNumber']?.toString() ?? '';
      final existingDesc = p['shortDescription']?.toString() ?? '';
      if (existingDesc.isNotEmpty) {
        _descriptionQuillController = _parseToController(existingDesc);
      }
      _targetAudienceController.text = p['targetAudience']?.toString() ?? '';
      _selectedCategory =
          p['category']?.toString().toLowerCase() ?? 'individual';
      _existingImageUrl = widget.policy!['imageUrl']?.toString();
      _isActive = p['isActive'] ?? true;

      // Map nested data back to controllers
      if (p['eligibility'] != null) {
        final e = p['eligibility'];
        _minPrincipalAgeController.text =
            e['minPrincipalAge']?.toString() ?? '18';
        _maxPrincipalAgeController.text =
            e['maxPrincipalAge']?.toString() ?? '65';
        _maxChildAgeController.text = e['maxChildAge']?.toString() ?? '25';
        _maxParentAgeController.text = e['maxParentAge']?.toString() ?? '85';
        _selectedMembership = e['membershipType']?.toString() ?? 'Individual';
        _minGroupSizeController.text = e['minGroupSize']?.toString() ?? '1';
        _allowDependents = e['allowDependents'] ?? true;
        _requiresMedical = e['requiresMedicalExam'] ?? false;
        _selectedResidency = e['residencyStatus']?.toString() ?? 'Resident';
        _selectedDocuments = List<String>.from(e['requiredDocuments'] ?? []);
      }

      _selectedFeatures = List<String>.from(p['features'] ?? []);
      _priceController.text = p['price']?.toString() ?? '';
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _policyNumberController.dispose();
    _descriptionQuillController.dispose();
    _targetAudienceController.dispose();
    _minPrincipalAgeController.dispose();
    _maxPrincipalAgeController.dispose();
    _maxChildAgeController.dispose();
    _maxParentAgeController.dispose();
    _minGroupSizeController.dispose();
    _priceController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: ImageSource.gallery);
    if (pickedFile != null) {
      setState(() => _coverImage = pickedFile);
    }
  }

  Future<void> _savePolicy() async {
    if (!_formKey.currentState!.validate()) return;
    if (_coverImage == null && _existingImageUrl == null) {
      NotificationService.showTopFlushbar('Please upload a policy image');
      return;
    }

    setState(() => _isSaving = true);

    try {
      String finalImageUrl = _existingImageUrl ?? '';
      if (_coverImage != null) {
        final storageRef = FirebaseStorage.instance.ref().child(
          'policy_images/${DateTime.now().millisecondsSinceEpoch}.jpg',
        );
        final uploadTask = await storageRef.putData(
          await _coverImage!.readAsBytes(),
        );
        finalImageUrl = await uploadTask.ref.getDownloadURL();
      }

      final policiesRef = FirebaseFirestore.instance.collection('policies');
      final Map<String, dynamic> policyData = {
        'name': _nameController.text.trim(),
        'category': _selectedCategory,
        'policyNumber': _policyNumberController.text.trim(),
        'imageUrl': finalImageUrl,
        'shortDescription': jsonEncode(
          _descriptionQuillController.document.toDelta().toJson(),
        ),
        'features': _selectedFeatures,
        'targetAudience': _targetAudienceController.text.trim(),
        'eligibility': {
          'minPrincipalAge':
              int.tryParse(_minPrincipalAgeController.text) ?? 18,
          'maxPrincipalAge':
              int.tryParse(_maxPrincipalAgeController.text) ?? 65,
          'maxChildAge': int.tryParse(_maxChildAgeController.text) ?? 25,
          'maxParentAge': int.tryParse(_maxParentAgeController.text) ?? 85,
          'membershipType': _selectedMembership,
          'minGroupSize': int.tryParse(_minGroupSizeController.text) ?? 1,
          'allowDependents': _allowDependents,
          'requiresMedicalExam': _requiresMedical,
          'residencyStatus': _selectedResidency,
          'requiredDocuments': _selectedDocuments,
        },
        'timestamp': FieldValue.serverTimestamp(),
        'isActive': _isActive,
        'price': double.tryParse(_priceController.text) ?? 0.0,
      };

      if (widget.policy != null) {
        await policiesRef
            .doc(widget.policy!['id'].toString())
            .update(policyData);
      } else {
        await policiesRef.add(policyData);
      }

      if (mounted) {
        Navigator.of(context).pop();
        NotificationService.showTopFlushbar('Policy saved successfully');
      }
    } catch (e) {
      if (mounted) NotificationService.showTopFlushbar('Error: $e');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  QuillController _parseToController(String content) {
    try {
      final decoded = jsonDecode(content);
      if (decoded is List) {
        return QuillController(
          document: Document.fromJson(decoded),
          selection: const TextSelection.collapsed(offset: 0),
        );
      }
    } catch (_) {}
    final doc = Document();
    doc.insert(0, content);
    return QuillController(
      document: doc,
      selection: const TextSelection.collapsed(offset: 0),
    );
  }

  Widget _buildQuillEditor(
    QuillController controller,
    bool isLight,
    Color themeColor, {
    String placeholder = '',
    double height = 160,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: isLight ? Colors.grey[100] : Colors.grey[900],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.withOpacity(0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          QuillSimpleToolbar(
            controller: controller,
            config: const QuillSimpleToolbarConfig(
              showBoldButton: true,
              showItalicButton: true,
              showUnderLineButton: true,
              showListBullets: true,
              showListNumbers: true,
              showListCheck: false,
              showDividers: false,
              showFontFamily: false,
              showFontSize: false,
              showSmallButton: false,
              showStrikeThrough: false,
              showInlineCode: false,
              showColorButton: false,
              showBackgroundColorButton: false,
              showClearFormat: false,
              showAlignmentButtons: false,
              showLeftAlignment: false,
              showCenterAlignment: false,
              showRightAlignment: false,
              showJustifyAlignment: false,
              showHeaderStyle: false,
              showCodeBlock: false,
              showQuote: false,
              showIndent: false,
              showLink: false,
              showUndo: false,
              showRedo: false,
              showDirection: false,
              showSearchButton: false,
              showSubscript: false,
              showSuperscript: false,
              showLineHeightButton: false,
            ),
          ),
          Divider(height: 1, color: Colors.grey.withOpacity(0.3)),
          SizedBox(
            height: height,
            child: QuillEditor.basic(
              controller: controller,
              config: QuillEditorConfig(
                placeholder: placeholder,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFieldLabel(String label, Color themeColor) {
    return Text(
      label,
      style: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: themeColor.withOpacity(0.8),
      ),
    );
  }

  InputDecoration _getDecoration(
    bool isLight,
    Color themeColor, {
    String? hint,
  }) {
    return InputDecoration(
      hintText: hint,
      filled: true,
      fillColor: isLight ? Colors.grey[100] : Colors.grey[900],
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.grey.withOpacity(0.3)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: themeColor, width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Colors.red),
      ),
    );
  }

  Widget _buildSectionHeader(String title, Color themeColor) {
    return Padding(
      padding: const EdgeInsets.only(top: 40, bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: themeColor,
            ),
          ),
          const Divider(thickness: 1),
        ],
      ),
    );
  }

  Widget _buildChipSelector(
    List<String> options,
    List<String> selected,
    Function(String, bool) onSelected,
    Color themeColor,
    bool isLight,
  ) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isLight ? Colors.grey[100] : Colors.grey[900],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.withOpacity(0.3)),
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children:
            options.map((opt) {
              final isSelected = selected.contains(opt);
              return FilterChip(
                label: Text(
                  opt,
                  style: TextStyle(
                    color:
                        isSelected
                            ? (isLight ? Colors.white : Colors.black)
                            : themeColor,
                    fontSize: 12,
                    fontWeight:
                        isSelected ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
                selected: isSelected,
                selectedColor: themeColor,
                checkmarkColor: isLight ? Colors.white : Colors.black,
                onSelected: (val) => onSelected(opt, val),
              );
            }).toList(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final themeColor = isLight ? Colors.teal[900]! : Colors.teal[100]!;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios),
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          ValueListenableBuilder<ThemeMode>(
            valueListenable: ThemeNotifier.themeMode,
            builder: (context, mode, _) {
              final currentIsLight =
                  mode == ThemeMode.light ||
                  (mode == ThemeMode.system &&
                      MediaQuery.of(context).platformBrightness ==
                          Brightness.light);
              return IconButton(
                icon: Icon(
                  currentIsLight ? Icons.brightness_4 : Icons.brightness_6,
                  color: themeColor,
                ),
                onPressed: () => ThemeNotifier.toggleTheme(),
              );
            },
          ),
          const SizedBox(width: 16),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 32),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.policy == null ? 'Add Policy' : 'Edit Policy',
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: themeColor,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Enter insurance policy details',
                style: TextStyle(color: Colors.grey[600], fontSize: 16),
              ),
              const SizedBox(height: 48),
              _buildFieldLabel('Policy Name', themeColor),
              const SizedBox(height: 12),
              TextFormField(
                controller: _nameController,
                decoration: _getDecoration(
                  isLight,
                  themeColor,
                  hint: 'e.g. Silver Health Plan',
                ),
                validator: (v) => v == null || v.isEmpty ? 'Required' : null,
              ),
              const SizedBox(height: 32),
              _buildFieldLabel('Category', themeColor),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: _selectedCategory,
                decoration: _getDecoration(isLight, themeColor),
                items:
                    _categories
                        .map(
                          (c) => DropdownMenuItem(
                            value: c['value']!,
                            child: Text(c['label']!),
                          ),
                        )
                        .toList(),
                onChanged: (v) => setState(() => _selectedCategory = v!),
              ),
              const SizedBox(height: 32),
              _buildFieldLabel('Policy Number', themeColor),
              const SizedBox(height: 12),
              TextFormField(
                controller: _policyNumberController,
                decoration: _getDecoration(
                  isLight,
                  themeColor,
                  hint: 'e.g. JUB-2024-001',
                ),
                validator: (v) => v == null || v.isEmpty ? 'Required' : null,
              ),
              const SizedBox(height: 32),
              _buildFieldLabel('Starting Price (KES)', themeColor),
              const SizedBox(height: 12),
              TextFormField(
                controller: _priceController,
                decoration: _getDecoration(
                  isLight,
                  themeColor,
                  hint: 'e.g. 4000',
                ),
                keyboardType: TextInputType.number,
                validator: (v) => v == null || v.isEmpty ? 'Required' : null,
              ),
              const SizedBox(height: 32),
              _buildFieldLabel('Description', themeColor),
              const SizedBox(height: 12),
              _buildQuillEditor(
                _descriptionQuillController,
                isLight,
                themeColor,
                placeholder: 'Full policy details...',
              ),
              const SizedBox(height: 16),
              SwitchListTile(
                title: const Text('Is Policy Active'),
                value: _isActive,
                onChanged: (v) => setState(() => _isActive = v),
                activeColor: themeColor,
                contentPadding: EdgeInsets.zero,
              ),
              const SizedBox(height: 32),
              _buildFieldLabel('Covered Features', themeColor),
              const SizedBox(height: 12),
              _buildChipSelector(
                _availableFeatures,
                _selectedFeatures,
                (opt, selected) {
                  setState(() {
                    selected
                        ? _selectedFeatures.add(opt)
                        : _selectedFeatures.remove(opt);
                  });
                },
                themeColor,
                isLight,
              ),

              _buildSectionHeader('Eligibility', themeColor),
              _buildFieldLabel('Membership Type', themeColor),
              DropdownButtonFormField<String>(
                value: _selectedMembership,
                items:
                    ['Individual', 'Family', 'SME', 'Corporate']
                        .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                        .toList(),
                onChanged: (v) => setState(() => _selectedMembership = v!),
                decoration: _getDecoration(isLight, themeColor),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildFieldLabel('Residency Status', themeColor),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<String>(
                          value: _selectedResidency,
                          items:
                              ['Resident', 'Non-Resident']
                                  .map(
                                    (e) => DropdownMenuItem(
                                      value: e,
                                      child: Text(e),
                                    ),
                                  )
                                  .toList(),
                          onChanged:
                              (v) => setState(() => _selectedResidency = v!),
                          decoration: _getDecoration(isLight, themeColor),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildFieldLabel('Min Group Size', themeColor),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _minGroupSizeController,
                          decoration: _getDecoration(isLight, themeColor),
                          keyboardType: TextInputType.number,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _buildFieldLabel('Principal Eligibility Age Range', themeColor),
              const SizedBox(height: 4),
              Text(
                'Minimum and maximum age for the main member (Principal) to join the policy.',
                style: TextStyle(
                  fontSize: 12,
                  color: themeColor.withOpacity(0.6),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _minPrincipalAgeController,
                      decoration: _getDecoration(
                        isLight,
                        themeColor,
                        hint: 'Min Age',
                      ),
                      keyboardType: TextInputType.number,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: TextFormField(
                      controller: _maxPrincipalAgeController,
                      decoration: _getDecoration(
                        isLight,
                        themeColor,
                        hint: 'Max Entry Age',
                      ),
                      keyboardType: TextInputType.number,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              SwitchListTile(
                title: const Text('Allow Dependents'),
                value: _allowDependents,
                onChanged: (v) => setState(() => _allowDependents = v),
                activeColor: themeColor,
                contentPadding: EdgeInsets.zero,
              ),
              SwitchListTile(
                title: const Text('Requires Medical Exam'),
                value: _requiresMedical,
                onChanged: (v) => setState(() => _requiresMedical = v),
                activeColor: themeColor,
                contentPadding: EdgeInsets.zero,
              ),
              const SizedBox(height: 16),
              _buildFieldLabel('Required Documents', themeColor),
              const SizedBox(height: 12),
              _buildChipSelector(
                _availableDocuments,
                _selectedDocuments,
                (opt, selected) {
                  setState(() {
                    selected
                        ? _selectedDocuments.add(opt)
                        : _selectedDocuments.remove(opt);
                  });
                },
                themeColor,
                isLight,
              ),

              _buildSectionHeader('Policy Assets', themeColor),
              _buildFieldLabel('Policy Image', themeColor),
              const SizedBox(height: 12),
              InkWell(
                onTap: _pickImage,
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  height: 150,
                  decoration: BoxDecoration(
                    color: isLight ? Colors.grey[100] : Colors.grey[900],
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.grey.withOpacity(0.3)),
                    image:
                        _coverImage != null || _existingImageUrl != null
                            ? DecorationImage(
                              image:
                                  _coverImage != null
                                      ? (kIsWeb
                                              ? NetworkImage(_coverImage!.path)
                                              : FileImage(
                                                File(_coverImage!.path),
                                              ))
                                          as ImageProvider
                                      : NetworkImage(_existingImageUrl!),
                              fit: BoxFit.cover,
                            )
                            : null,
                  ),
                  child:
                      _coverImage == null && _existingImageUrl == null
                          ? Padding(
                            padding: const EdgeInsets.symmetric(vertical: 24),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.add_photo_alternate,
                                  size: 40,
                                  color: Colors.grey[500],
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  'Tap to upload image',
                                  style: TextStyle(color: Colors.grey[500]),
                                ),
                              ],
                            ),
                          )
                          : null,
                ),
              ),
              const SizedBox(height: 48),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _isSaving ? null : _savePolicy,
                  style: FilledButton.styleFrom(
                    backgroundColor: themeColor,
                    foregroundColor: isLight ? Colors.white : Colors.black,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 20),
                  ),
                  child:
                      _isSaving
                          ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                          : const Text(
                            'Save Policy',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                ),
              ),
              const SizedBox(height: 48),
            ],
          ),
        ),
      ),
    );
  }
}
