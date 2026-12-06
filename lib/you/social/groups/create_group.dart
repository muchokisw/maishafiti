import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:maishafiti/services/theme_notifier.dart';

class CreateGroupPage extends StatefulWidget {
  const CreateGroupPage({super.key});

  @override
  State<CreateGroupPage> createState() => _CreateGroupPageState();
}

class _CreateGroupPageState extends State<CreateGroupPage> {
  final _fs = FirebaseFirestore.instance;
  String get _uid => FirebaseAuth.instance.currentUser?.uid ?? '';

  final _nameCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _searchCtrl = TextEditingController();

  bool _isPublic = true;
  Uint8List? _avatarBytes;
  String? _avatarUrl;
  bool _isUploading = false;
  bool _isCreating = false;

  final Map<String, Map<String, dynamic>> _selectedMembers = {};
  List<Map<String, dynamic>> _searchResults = [];
  bool _isLoadingSearch = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickAvatar() async {
    final picker = ImagePicker();
    final image = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 70,
    );
    if (image == null) return;
    setState(() => _isUploading = true);
    final bytes = await image.readAsBytes();
    final ref = FirebaseStorage.instance
        .ref()
        .child('group_avatars')
        .child('${DateTime.now().millisecondsSinceEpoch}.jpg');
    await ref.putData(bytes);
    final url = await ref.getDownloadURL();
    if (mounted) {
      setState(() {
        _avatarBytes = bytes;
        _avatarUrl = url;
        _isUploading = false;
      });
    }
  }

  Future<void> _searchUsers(String val) async {
    final query = val.trim().toLowerCase();
    if (query.isEmpty) {
      setState(() => _searchResults = []);
      return;
    }
    setState(() => _isLoadingSearch = true);
    final usersSnap =
        await FirebaseFirestore.instance.collection('users').get();
    final socialSnap =
        await FirebaseFirestore.instance.collection('socialUsers').get();

    if (_searchCtrl.text.trim().toLowerCase() != query) return;

    final usersAll = Map<String, dynamic>.fromEntries(
      usersSnap.docs.map((d) => MapEntry(d.id, d.data())),
    );
    final socialAll = Map<String, dynamic>.fromEntries(
      socialSnap.docs.map((d) => MapEntry(d.id, d.data())),
    );

    final found = <Map<String, dynamic>>[];
    for (final entry in usersAll.entries) {
      if (entry.key == _uid) continue;
      final data = Map<String, dynamic>.from(entry.value as Map);
      final name = (data['displayName'] ?? '').toString().toLowerCase();
      final email = (data['email'] ?? '').toString().toLowerCase();
      final social =
          socialAll[entry.key] is Map
              ? Map<String, dynamic>.from(socialAll[entry.key] as Map)
              : <String, dynamic>{};
      final username = (social['username'] ?? '').toString().toLowerCase();

      if (name.contains(query) ||
          email.contains(query) ||
          username.contains(query)) {
        found.add({
          'uid': entry.key,
          'displayName': data['displayName'] ?? 'User',
          'username': social['username'],
          'photoUrl': data['photoUrl'],
        });
      }
    }

    if (mounted) {
      setState(() {
        _searchResults = found;
        _isLoadingSearch = false;
      });
    }
  }

  Future<void> _createGroup() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) return;
    setState(() => _isCreating = true);
    try {
      final groupRef = _fs.collection('groups').doc();
      final groupId = groupRef.id;
      final now = DateTime.now().millisecondsSinceEpoch;
      await groupRef.set({
        'name': name,
        'description': _descCtrl.text.trim(),
        'isPublic': _isPublic,
        'createdBy': _uid,
        'createdAt': now,
        'memberCount': _selectedMembers.length + 1,
        'avatarUrl': _avatarUrl ?? '',
      });
      await _fs.collection('groupMembers').doc('${groupId}_$_uid').set({
        'groupId': groupId,
        'userId': _uid,
        'joinedAt': now,
        'role': 'admin',
        'isActive': true,
      });
      for (final memberUid in _selectedMembers.keys) {
        await _fs.collection('groupMembers').doc('${groupId}_$memberUid').set({
          'groupId': groupId,
          'userId': memberUid,
          'joinedAt': now,
          'role': 'member',
          'isActive': true,
        });
      }
      if (mounted) Navigator.pop(context, true);
    } finally {
      if (mounted) setState(() => _isCreating = false);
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
                'Create Group',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: themeColor,
                ),
              ),
            ),
            const SizedBox(height: 24),
            Center(
              child: GestureDetector(
                onTap: _pickAvatar,
                child: CircleAvatar(
                  radius: 48,
                  backgroundColor: themeColor.withOpacity(0.1),
                  backgroundImage:
                      _avatarBytes != null ? MemoryImage(_avatarBytes!) : null,
                  child:
                      _isUploading
                          ? const CircularProgressIndicator()
                          : _avatarBytes == null
                          ? Icon(
                            Symbols.add_a_photo,
                            color: themeColor,
                            size: 32,
                          )
                          : null,
                ),
              ),
            ),
            const SizedBox(height: 24),
            TextField(
              controller: _nameCtrl,
              decoration: _inputDec('Group Name'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _descCtrl,
              maxLines: 3,
              decoration: _inputDec('Description (optional)'),
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Public Group'),
              value: _isPublic,
              activeColor: themeColor,
              onChanged: (v) => setState(() => _isPublic = v),
            ),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: Text(
                'Add Members',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: themeColor,
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _searchCtrl,
              onChanged: _searchUsers,
              decoration: _inputDec(
                'Search users...',
                prefixIcon: Icon(Symbols.search, color: themeColor),
              ),
            ),
            if (_isLoadingSearch)
              const Padding(
                padding: EdgeInsets.all(12),
                child: Center(child: CircularProgressIndicator()),
              ),
            if (_searchResults.isNotEmpty)
              Container(
                height: 160,
                margin: const EdgeInsets.only(top: 8),
                child: ListView.builder(
                  itemCount: _searchResults.length,
                  itemBuilder: (_, i) {
                    final u = _searchResults[i];
                    final isSelected = _selectedMembers.containsKey(u['uid']);
                    final initial =
                        (u['displayName'] ?? '?')
                            .toString()
                            .substring(0, 1)
                            .toUpperCase();
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        backgroundColor: themeColor.withOpacity(0.1),
                        child:
                            u['photoUrl'] != null &&
                                    u['photoUrl'].toString().isNotEmpty
                                ? ClipOval(
                                  child: Image.network(
                                    u['photoUrl'],
                                    fit: BoxFit.cover,
                                    width: 40,
                                    height: 40,
                                  ),
                                )
                                : Text(
                                  initial,
                                  style: TextStyle(
                                    color: themeColor,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                      ),
                      title: Text(u['displayName']),
                      subtitle: Text(
                        u['username'] != null ? '@${u['username']}' : '',
                      ),
                      trailing: IconButton(
                        icon: Icon(
                          isSelected ? Symbols.check : Symbols.add,
                          color: themeColor,
                        ),
                        onPressed: () {
                          setState(() {
                            if (isSelected) {
                              _selectedMembers.remove(u['uid']);
                            } else {
                              _selectedMembers[u['uid']] = u;
                            }
                          });
                        },
                      ),
                    );
                  },
                ),
              ),
            if (_selectedMembers.isNotEmpty) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children:
                    _selectedMembers.entries.map((e) {
                      return Chip(
                        label: Text(e.value['displayName']),
                        onDeleted:
                            () =>
                                setState(() => _selectedMembers.remove(e.key)),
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
                onPressed: _isCreating ? null : _createGroup,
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
                        : const Text(
                          'Create Group',
                          style: TextStyle(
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
}
