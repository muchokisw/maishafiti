import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:maishafiti/services/notification_service.dart';
import 'package:maishafiti/services/theme_notifier.dart';

class CreateChallengePage extends StatefulWidget {
  final Map<String, dynamic>? challenge;
  final String? challengeId;
  const CreateChallengePage({super.key, this.challenge, this.challengeId});

  @override
  State<CreateChallengePage> createState() => _CreateChallengePageState();
}

class _CreateChallengePageState extends State<CreateChallengePage> {
  final _fs = FirebaseFirestore.instance;
  String get _uid => FirebaseAuth.instance.currentUser?.uid ?? '';

  final _titleCtrl = TextEditingController();
  final _descCtrl = TextEditingController();

  // Metric + target
  String _metric = 'steps';
  final _targetCtrl = TextEditingController(text: '10000');
  String _unit = 'steps';

  // Image
  Uint8List? _imageBytes;
  String? _imageUrl;
  bool _isUploading = false;

  // Dates
  DateTime _startDate = DateTime.now();
  DateTime _endDate = DateTime.now().add(const Duration(days: 7));

  // Scope
  String _scope = 'public'; // 'public' | 'friends' | 'group'

  // Group scope
  List<Map<String, dynamic>> _userGroups = [];
  bool _loadingGroups = false;
  String? _selectedGroupId;

  bool _isCreating = false;

  static const _metricOptions = [
    {
      'value': 'steps',
      'label': 'Steps',
      'unit': 'steps',
      'icon': Symbols.directions_walk,
    },
    {
      'value': 'distance',
      'label': 'Distance',
      'unit': 'km',
      'icon': Symbols.route,
    },
    {
      'value': 'calories',
      'label': 'Calories',
      'unit': 'kcal',
      'icon': Symbols.local_fire_department,
    },
  ];

  bool get _isEditing => widget.challengeId != null;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _targetCtrl.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    final c = widget.challenge;
    if (c != null) {
      _titleCtrl.text = c['title']?.toString() ?? '';
      _descCtrl.text = c['description']?.toString() ?? '';
      _metric = c['metric']?.toString() ?? 'steps';
      _unit = c['unit']?.toString() ?? 'steps';
      _targetCtrl.text = c['target']?.toString() ?? '10000';
      final start = c['startDate'];
      if (start is int) _startDate = DateTime.fromMillisecondsSinceEpoch(start);
      final end = c['endDate'];
      if (end is int) _endDate = DateTime.fromMillisecondsSinceEpoch(end);
      _scope = c['scope']?.toString() ?? 'public';
      _imageUrl = c['imageUrl']?.toString();
      _selectedGroupId = c['groupId']?.toString();
      if (_scope == 'group') {
        WidgetsBinding.instance.addPostFrameCallback((_) => _loadUserGroups());
      }
    }
  }

  InputDecoration _inputDec(String hint, {Widget? prefixIcon}) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final themeColor = isLight ? Colors.teal[900]! : Colors.teal[100]!;
    return InputDecoration(
      hintText: hint,
      prefixIcon: prefixIcon,
      filled: true,
      fillColor: isLight ? Colors.grey[100] : Colors.grey[800],
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(24),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(24),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(24),
        borderSide: BorderSide(color: themeColor, width: 2),
      ),
      contentPadding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
    );
  }

  Future<void> _pickDate({required bool isStart}) async {
    final initial = isStart ? _startDate : _endDate;
    final first = isStart ? DateTime.now() : _startDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked == null) return;
    setState(() {
      if (isStart) {
        _startDate = picked;
        if (_endDate.isBefore(_startDate)) {
          _endDate = _startDate.add(const Duration(days: 7));
        }
      } else {
        _endDate = picked;
      }
    });
  }

  String _fmtDate(DateTime d) =>
      '${d.day} ${['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'][d.month - 1]} ${d.year}';

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final image = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 75,
    );
    if (image == null) return;
    setState(() => _isUploading = true);
    final bytes = await image.readAsBytes();
    final ref = FirebaseStorage.instance
        .ref()
        .child('challenge_images')
        .child('${DateTime.now().millisecondsSinceEpoch}.jpg');
    await ref.putData(bytes);
    final url = await ref.getDownloadURL();
    if (mounted) {
      setState(() {
        _imageBytes = bytes;
        _imageUrl = url;
        _isUploading = false;
      });
    }
  }

  Future<void> _loadUserGroups() async {
    if (_userGroups.isNotEmpty) return;
    setState(() => _loadingGroups = true);
    final snap =
        await _fs
            .collection('groupMembers')
            .where('userId', isEqualTo: _uid)
            .get();
    final groups = <Map<String, dynamic>>[];
    for (final doc in snap.docs) {
      final data = doc.data();
      if (data['isActive'] != true) continue;
      final groupId = data['groupId']?.toString() ?? '';
      if (groupId.isEmpty) continue;
      final gSnap = await _fs.collection('groups').doc(groupId).get();
      if (gSnap.exists) {
        groups.add({'id': groupId, ...gSnap.data()!});
      }
    }
    if (mounted)
      setState(() {
        _userGroups = groups;
        _loadingGroups = false;
      });
  }

  Future<void> _enrollParticipants(String challengeId) async {
    final toEnroll = <String>{};
    if (_scope == 'friends') {
      final snap =
          await _fs.collection('friends').doc(_uid).collection('list').get();
      toEnroll.addAll(snap.docs.map((d) => d.id));
    } else if (_scope == 'group' && _selectedGroupId != null) {
      final snap =
          await _fs
              .collection('groupMembers')
              .where('groupId', isEqualTo: _selectedGroupId!)
              .get();
      for (final doc in snap.docs) {
        final data = doc.data();
        if (data['isActive'] != true) continue;
        final uid = data['userId']?.toString() ?? '';
        if (uid.isEmpty || uid == _uid) continue;
        toEnroll.add(uid);
      }
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    final futures =
        toEnroll
            .map(
              (uid) => _fs
                  .collection('challengeParticipants')
                  .doc('${challengeId}_$uid')
                  .set({
                    'challengeId': challengeId,
                    'userId': uid,
                    'joinedAt': now,
                    'currentValue': 0,
                    'completed': false,
                  }),
            )
            .toList();
    if (futures.isNotEmpty) await Future.wait(futures);
  }

  Future<void> _create() async {
    final title = _titleCtrl.text.trim();
    if (title.isEmpty) {
      NotificationService.showTopFlushbar('Please enter a title.');
      return;
    }
    if (_imageUrl == null) {
      NotificationService.showTopFlushbar('Please add a challenge image.');
      return;
    }
    if (_scope == 'group' && _selectedGroupId == null) {
      NotificationService.showTopFlushbar('Please select a group.');
      return;
    }
    final target = double.tryParse(_targetCtrl.text.trim()) ?? 0;
    if (target <= 0) {
      NotificationService.showTopFlushbar('Please enter a valid target.');
      return;
    }

    setState(() => _isCreating = true);
    try {
      final now = DateTime.now().millisecondsSinceEpoch;
      if (_isEditing) {
        await _fs.collection('challenges').doc(widget.challengeId!).update({
          'title': title,
          'description': _descCtrl.text.trim(),
          'metric': _metric,
          'target': target,
          'unit': _unit,
          'startDate': _startDate.millisecondsSinceEpoch,
          'endDate': _endDate.millisecondsSinceEpoch,
          'scope': _scope,
          'imageUrl': _imageUrl!,
          if (_scope == 'group' && _selectedGroupId != null)
            'groupId': _selectedGroupId!,
        });
      } else {
        final challengeRef = _fs.collection('challenges').doc();
        final challengeId = challengeRef.id;
        await challengeRef.set({
          'title': title,
          'description': _descCtrl.text.trim(),
          'metric': _metric,
          'target': target,
          'unit': _unit,
          'startDate': _startDate.millisecondsSinceEpoch,
          'endDate': _endDate.millisecondsSinceEpoch,
          'scope': _scope,
          'isActive': true,
          'createdBy': _uid,
          'imageUrl': _imageUrl!,
          if (_scope == 'group' && _selectedGroupId != null)
            'groupId': _selectedGroupId!,
        });
        await _fs
            .collection('challengeParticipants')
            .doc('${challengeId}_$_uid')
            .set({
              'challengeId': challengeId,
              'userId': _uid,
              'joinedAt': now,
              'currentValue': 0,
              'completed': false,
            });
        await _enrollParticipants(challengeId);
      }
      if (mounted) Navigator.pop(context, true);
    } finally {
      if (mounted) setState(() => _isCreating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final themeColor = isLight ? Colors.teal[900]! : Colors.teal[100]!;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios, color: themeColor),
          onPressed: () => Navigator.of(context).pop(),
        ),
        toolbarHeight: 72,
        actions: [
          ValueListenableBuilder<ThemeMode>(
            valueListenable: ThemeNotifier.themeMode,
            builder: (context, mode, _) {
              return IconButton(
                icon: Icon(
                  mode == ThemeMode.light
                      ? Icons.brightness_4
                      : Icons.brightness_6,
                  color: themeColor,
                ),
                onPressed: ThemeNotifier.toggleTheme,
              );
            },
          ),
          const SizedBox(width: 16),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 40),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Text(
                _isEditing ? 'Edit Challenge' : 'Create Challenge',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: themeColor,
                ),
              ),
            ),
            const SizedBox(height: 24),
            // ── Challenge image (required) ───────────────────────────────
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: Text(
                'Challenge Image',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: themeColor,
                ),
              ),
            ),
            const SizedBox(height: 12),
            GestureDetector(
              onTap: _isUploading ? null : _pickImage,
              child: Container(
                height: 160,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: isLight ? Colors.grey[100] : Colors.grey[800],
                  borderRadius: BorderRadius.circular(16),
                ),
                child:
                    _isUploading
                        ? const Center(child: CircularProgressIndicator())
                        : _imageBytes != null
                        ? ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: Image.memory(
                            _imageBytes!,
                            fit: BoxFit.cover,
                            width: double.infinity,
                          ),
                        )
                        : _imageUrl != null
                        ? ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: Image.network(
                            _imageUrl!,
                            fit: BoxFit.cover,
                            width: double.infinity,
                          ),
                        )
                        : Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Symbols.add_photo_alternate,
                              size: 36,
                              color: themeColor,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Tap to add image',
                              style: TextStyle(
                                color: themeColor,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
              ),
            ),
            const SizedBox(height: 24),
            TextField(
              controller: _titleCtrl,
              decoration: _inputDec('Challenge Title'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _descCtrl,
              maxLines: 3,
              decoration: _inputDec('Description (optional)'),
            ),
            const SizedBox(height: 24),

            // ── Metric picker ────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: Text(
                'Metric',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: themeColor,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children:
                  _metricOptions.map((m) {
                    final selected = _metric == m['value'];
                    return GestureDetector(
                      onTap:
                          () => setState(() {
                            _metric = m['value'] as String;
                            _unit = m['unit'] as String;
                          }),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color:
                              selected
                                  ? themeColor
                                  : (isLight
                                      ? Colors.grey[100]
                                      : Colors.grey[800]),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              m['icon'] as IconData,
                              size: 16,
                              color:
                                  selected
                                      ? (isLight ? Colors.white : Colors.black)
                                      : themeColor,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              m['label'] as String,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color:
                                    selected
                                        ? (isLight
                                            ? Colors.white
                                            : Colors.black)
                                        : null,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
            ),
            const SizedBox(height: 20),

            // ── Target ───────────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: Text(
                'Target',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: themeColor,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _targetCtrl,
                    keyboardType: TextInputType.number,
                    decoration: _inputDec('Amount'),
                  ),
                ),
                const SizedBox(width: 12),
                Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: Text(
                    _unit,
                    style: TextStyle(
                      color: themeColor,
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),

            // ── Date range ───────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: Text(
                'Duration',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: themeColor,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: () => _pickDate(isStart: true),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 16,
                      ),
                      decoration: BoxDecoration(
                        color: isLight ? Colors.grey[100] : Colors.grey[800],
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Start',
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey[500],
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _fmtDate(_startDate),
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: GestureDetector(
                    onTap: () => _pickDate(isStart: false),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 16,
                      ),
                      decoration: BoxDecoration(
                        color: isLight ? Colors.grey[100] : Colors.grey[800],
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'End',
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey[500],
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _fmtDate(_endDate),
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),

            // ── Scope ────────────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: Text(
                'Scope',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: themeColor,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _scopeChip(
                  'public',
                  'Public',
                  Symbols.public,
                  themeColor,
                  isLight,
                ),
                _scopeChip(
                  'friends',
                  'Friends',
                  Symbols.group,
                  themeColor,
                  isLight,
                ),
                _scopeChip(
                  'group',
                  'Group',
                  Symbols.groups,
                  themeColor,
                  isLight,
                ),
              ],
            ),
            if (_scope == 'group') ...[
              const SizedBox(height: 16),
              if (_loadingGroups)
                const Center(child: CircularProgressIndicator())
              else if (_userGroups.isEmpty)
                Text(
                  'You are not in any groups.',
                  style: TextStyle(color: Colors.grey[500], fontSize: 14),
                )
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children:
                      _userGroups.map((g) {
                        final gId = g['id'] as String;
                        final gName = (g['name'] ?? 'Group').toString();
                        final sel = _selectedGroupId == gId;
                        return GestureDetector(
                          onTap:
                              () => setState(() {
                                _selectedGroupId = gId;
                              }),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 150),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color:
                                  sel
                                      ? themeColor
                                      : (isLight
                                          ? Colors.grey[100]
                                          : Colors.grey[800]),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              gName,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color:
                                    sel
                                        ? (isLight
                                            ? Colors.white
                                            : Colors.black)
                                        : null,
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                ),
            ],
            const SizedBox(height: 32),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: themeColor,
                  minimumSize: const Size.fromHeight(56),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                  ),
                ),
                onPressed: _isCreating ? null : _create,
                child:
                    _isCreating
                        ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                        : Text(
                          _isEditing ? 'Save Changes' : 'Create Challenge',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _scopeChip(
    String value,
    String label,
    IconData icon,
    Color themeColor,
    bool isLight,
  ) {
    final selected = _scope == value;
    return GestureDetector(
      onTap: () {
        setState(() => _scope = value);
        if (value == 'group') _loadUserGroups();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color:
              selected
                  ? themeColor
                  : (isLight ? Colors.grey[100] : Colors.grey[800]),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 16,
              color:
                  selected
                      ? (isLight ? Colors.white : Colors.black)
                      : themeColor,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color:
                    selected ? (isLight ? Colors.white : Colors.black) : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
