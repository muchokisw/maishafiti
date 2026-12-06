import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'group_details.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_symbols_icons/symbols.dart';

class GroupsPage extends StatefulWidget {
  const GroupsPage({super.key});

  @override
  State<GroupsPage> createState() => GroupsPageState();
}

class GroupsPageState extends State<GroupsPage> {
  final _fs = FirebaseFirestore.instance;
  String _activeTab = 'mine'; // 'mine' | 'discover'
  String _searchQuery = '';
  final Set<String> _pendingGroupIds = {}; // groups with pending join requests
  final Set<String> _joinedGroupIds = {}; // groups already a member of

  String get _uid => FirebaseAuth.instance.currentUser?.uid ?? '';

  final FocusNode _discoverFocusNode = FocusNode();
  bool _discoverFocused = false;
  late Future<List<Map<String, dynamic>>> _myGroupsFuture;

  @override
  void initState() {
    super.initState();
    _discoverFocusNode.addListener(() {
      setState(() => _discoverFocused = _discoverFocusNode.hasFocus);
    });
    _myGroupsFuture = _loadPendingGroups().then((_) => _fetchMyGroups());
  }

  Future<void> _loadPendingGroups() async {
    final snap =
        await _fs
            .collection('groupMembers')
            .where('userId', isEqualTo: _uid)
            .get();
    if (!mounted) return;
    final pending = <String>{};
    final joined = <String>{};
    for (final doc in snap.docs) {
      final data = doc.data();
      final groupId = data['groupId']?.toString() ?? '';
      if (groupId.isEmpty) continue;
      if (data['isActive'] == false) {
        pending.add(groupId);
      } else {
        joined.add(groupId);
      }
    }
    if (mounted)
      setState(() {
        _pendingGroupIds.addAll(pending);
        _joinedGroupIds.addAll(joined);
      });
  }

  @override
  void dispose() {
    _discoverFocusNode.dispose();
    super.dispose();
  }

  Future<List<Map<String, dynamic>>> _fetchMyGroups() async {
    // Relies on _joinedGroupIds populated by _loadPendingGroups()
    final myGroups = <Map<String, dynamic>>[];
    for (final groupId in _joinedGroupIds) {
      final gSnap = await _fs.collection('groups').doc(groupId).get();
      if (gSnap.exists) {
        final data = gSnap.data()!;
        if ((data['name'] ?? '').toString().trim().isEmpty) continue;
        myGroups.add({'id': groupId, ...data});
      }
    }
    return myGroups;
  }

  Future<List<Map<String, dynamic>>> _fetchPublicGroups() async {
    final snap =
        await _fs.collection('groups').where('isPublic', isEqualTo: true).get();
    final query = _searchQuery.trim().toLowerCase();
    final List<Map<String, dynamic>> found = [];
    for (final doc in snap.docs) {
      final data = doc.data();
      final name = (data['name'] ?? '').toString().trim();
      if (name.isEmpty) continue;
      if (query.isEmpty || name.toLowerCase().contains(query)) {
        found.add({'id': doc.id, ...data});
      }
    }
    return found;
  }

  Future<void> _joinGroup(String groupId, {bool isPublic = true}) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    if (isPublic) {
      await _fs.collection('groupMembers').doc('${groupId}_$_uid').set({
        'groupId': groupId,
        'userId': _uid,
        'joinedAt': now,
        'role': 'member',
        'isActive': true,
      });
      await _fs.collection('groups').doc(groupId).update({
        'memberCount': FieldValue.increment(1),
      });
    } else {
      await _fs.collection('groupMembers').doc('${groupId}_$_uid').set({
        'groupId': groupId,
        'userId': _uid,
        'requestedAt': now,
        'role': 'member',
        'isActive': false,
      });
    }
    if (isPublic) {
      _joinedGroupIds.add(groupId);
    } else {
      _pendingGroupIds.add(groupId);
    }
    setState(() => _myGroupsFuture = _fetchMyGroups());
  }

  Future<void> showActionSheet(BuildContext context) async {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final themeColor = isLight ? Colors.teal[900]! : Colors.teal[100]!;

    showModalBottomSheet(
      context: context,
      isDismissible: true,
      enableDrag: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black26,
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
          child: Container(
            decoration: BoxDecoration(
              color: isLight ? Colors.grey[100] : Colors.grey[900],
              borderRadius: BorderRadius.circular(28),
            ),
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey[400],
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _buildBottomMenuButton(
                      context,
                      label: 'Create Group',
                      icon: Symbols.group_add,
                      onPressed: () {
                        Navigator.pop(ctx);
                        _showCreateDialog(context, themeColor);
                      },
                    ),
                    _buildBottomMenuButton(
                      context,
                      label: 'Join Group',
                      icon: Symbols.search,
                      onPressed: () {
                        Navigator.pop(ctx);
                        _showJoinDialog(context, themeColor);
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildBottomMenuButton(
    BuildContext context, {
    required String label,
    required IconData icon,
    required VoidCallback onPressed,
  }) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final themeColor = isLight ? Colors.teal[900]! : Colors.teal[100]!;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Icon(icon, size: 48, weight: 600, color: themeColor),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: themeColor,
          ),
        ),
      ],
    );
  }

  Future<void> _showCreateDialog(
    BuildContext context,
    Color? themeColor,
  ) async {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final nameCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final searchCtrl = TextEditingController();

    bool isPublic = true;
    Uint8List? avatarBytes;
    String? avatarUrl;
    bool isUploading = false;

    Map<String, Map<String, dynamic>> selectedMembers = {}; // uid -> info
    List<Map<String, dynamic>> searchResults = [];
    bool isLoadingSearch = false;

    await showDialog(
      context: context,
      builder:
          (dialogCtx) => StatefulBuilder(
            builder:
                (dialogCtx, setDialogState) => Dialog(
                  backgroundColor: isLight ? Colors.white : Colors.grey[900],
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(28),
                  ),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Create Group',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: themeColor,
                          ),
                        ),
                        const SizedBox(height: 20),
                        Center(
                          child: GestureDetector(
                            onTap: () async {
                              final picker = ImagePicker();
                              final image = await picker.pickImage(
                                source: ImageSource.gallery,
                                imageQuality: 70,
                              );
                              if (image == null) return;
                              setDialogState(() => isUploading = true);
                              final bytes = await image.readAsBytes();
                              final ref = FirebaseStorage.instance
                                  .ref()
                                  .child('group_avatars')
                                  .child(
                                    '${DateTime.now().millisecondsSinceEpoch}.jpg',
                                  );
                              await ref.putData(bytes);
                              final url = await ref.getDownloadURL();
                              setDialogState(() {
                                avatarBytes = bytes;
                                avatarUrl = url;
                                isUploading = false;
                              });
                            },
                            child: CircleAvatar(
                              radius: 40,
                              backgroundColor: themeColor?.withOpacity(0.1),
                              backgroundImage:
                                  avatarBytes != null
                                      ? MemoryImage(avatarBytes!)
                                      : null,
                              child:
                                  isUploading
                                      ? const CircularProgressIndicator()
                                      : avatarBytes == null
                                      ? Icon(
                                        Symbols.add_a_photo,
                                        color: themeColor,
                                      )
                                      : null,
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                        TextField(
                          controller: nameCtrl,
                          decoration: _getDialogInputDecoration(
                            isLight,
                            'Group Name',
                            themeColor!,
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: descCtrl,
                          maxLines: 2,
                          decoration: _getDialogInputDecoration(
                            isLight,
                            'Description',
                            themeColor,
                          ),
                        ),
                        const SizedBox(height: 8),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Public Group'),
                          value: isPublic,
                          activeColor: themeColor,
                          onChanged: (v) => setDialogState(() => isPublic = v),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Add Members',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: themeColor,
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: searchCtrl,
                          decoration: _getDialogInputDecoration(
                            isLight,
                            '',
                            themeColor,
                            prefixIcon: const Icon(Symbols.search),
                          ),
                          onChanged: (val) async {
                            final query = val.trim().toLowerCase();
                            if (query.isEmpty) {
                              setDialogState(() => searchResults = []);
                              return;
                            }
                            setDialogState(() => isLoadingSearch = true);
                            final usersSnap =
                                await FirebaseFirestore.instance
                                    .collection('users')
                                    .get();
                            final socialSnap =
                                await FirebaseFirestore.instance
                                    .collection('socialUsers')
                                    .get();

                            final usersAll = Map<String, dynamic>.fromEntries(
                              usersSnap.docs.map(
                                (d) => MapEntry(d.id, d.data()),
                              ),
                            );
                            final socialAll = Map<String, dynamic>.fromEntries(
                              socialSnap.docs.map(
                                (d) => MapEntry(d.id, d.data()),
                              ),
                            );

                            final found = <Map<String, dynamic>>[];
                            for (final entry in usersAll.entries) {
                              if (entry.key == _uid) continue;
                              final data = Map<String, dynamic>.from(
                                entry.value as Map,
                              );
                              final name =
                                  (data['displayName'] ?? '')
                                      .toString()
                                      .toLowerCase();
                              final email =
                                  (data['email'] ?? '')
                                      .toString()
                                      .toLowerCase();
                              final social =
                                  socialAll[entry.key] is Map
                                      ? Map<String, dynamic>.from(
                                        socialAll[entry.key] as Map,
                                      )
                                      : {};
                              final username =
                                  (social['username'] ?? '')
                                      .toString()
                                      .toLowerCase();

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
                            setDialogState(() {
                              searchResults = found;
                              isLoadingSearch = false;
                            });
                          },
                        ),
                        if (isLoadingSearch)
                          const Center(
                            child: Padding(
                              padding: EdgeInsets.all(8.0),
                              child: CircularProgressIndicator(),
                            ),
                          ),
                        if (searchResults.isNotEmpty)
                          Container(
                            height: 150,
                            margin: const EdgeInsets.only(top: 8),
                            child: ListView.builder(
                              itemCount: searchResults.length,
                              itemBuilder: (ctx, i) {
                                final u = searchResults[i];
                                final isSelected = selectedMembers.containsKey(
                                  u['uid'],
                                );
                                return ListTile(
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  contentPadding: EdgeInsets.zero,
                                  title: Text(u['displayName']),
                                  subtitle: Text(
                                    u['username'] != null
                                        ? '@${u['username']}'
                                        : '',
                                  ),
                                  trailing: IconButton(
                                    icon: Icon(
                                      isSelected ? Symbols.check : Symbols.add,
                                      color: themeColor,
                                    ),
                                    onPressed: () {
                                      setDialogState(() {
                                        if (isSelected) {
                                          selectedMembers.remove(u['uid']);
                                        } else {
                                          selectedMembers[u['uid']] = u;
                                        }
                                      });
                                    },
                                  ),
                                );
                              },
                            ),
                          ),
                        if (selectedMembers.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            children:
                                selectedMembers.entries.map((e) {
                                  return Chip(
                                    label: Text(e.value['displayName']),
                                    onDeleted: () {
                                      setDialogState(() {
                                        selectedMembers.remove(e.key);
                                      });
                                    },
                                  );
                                }).toList(),
                          ),
                        ],
                        const SizedBox(height: 24),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            TextButton(
                              onPressed: () => Navigator.pop(dialogCtx),
                              child: const Text('Cancel'),
                            ),
                            const SizedBox(width: 8),
                            FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: themeColor,
                              ),
                              onPressed: () async {
                                final name = nameCtrl.text.trim();
                                if (name.isEmpty) return;
                                final groupRef = _fs.collection('groups').doc();
                                final groupId = groupRef.id;
                                final now =
                                    DateTime.now().millisecondsSinceEpoch;
                                await groupRef.set({
                                  'name': name,
                                  'description': descCtrl.text.trim(),
                                  'isPublic': isPublic,
                                  'createdBy': _uid,
                                  'createdAt': now,
                                  'memberCount': selectedMembers.length + 1,
                                  'avatarUrl': avatarUrl ?? '',
                                });
                                // Add creator as admin
                                await _fs
                                    .collection('groupMembers')
                                    .doc('${groupId}_$_uid')
                                    .set({
                                      'groupId': groupId,
                                      'userId': _uid,
                                      'joinedAt': now,
                                      'role': 'admin',
                                      'isActive': true,
                                    });
                                // Add invited members
                                for (final memberUid in selectedMembers.keys) {
                                  await _fs
                                      .collection('groupMembers')
                                      .doc('${groupId}_$memberUid')
                                      .set({
                                        'groupId': groupId,
                                        'userId': memberUid,
                                        'joinedAt': now,
                                        'role': 'member',
                                        'isActive': true,
                                      });
                                }
                                if (dialogCtx.mounted) Navigator.pop(dialogCtx);
                                _refresh();
                              },
                              child: const Text('Create'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
          ),
    );
  }

  Future<void> _showJoinDialog(BuildContext context, Color? themeColor) async {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final searchCtrl = TextEditingController();
    List<Map<String, dynamic>> results = [];
    bool isLoading = false;

    await showDialog(
      context: context,
      builder:
          (dialogCtx) => StatefulBuilder(
            builder:
                (dialogCtx, setDialogState) => Dialog(
                  backgroundColor: isLight ? Colors.white : Colors.grey[900],
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(28),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Join Group',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: themeColor,
                          ),
                        ),
                        const SizedBox(height: 20),
                        TextField(
                          controller: searchCtrl,
                          autofocus: true,
                          decoration: _getDialogInputDecoration(
                            isLight,
                            'Search public groups...',
                            themeColor!,
                            prefixIcon: const Icon(Symbols.search),
                          ),
                          onChanged: (val) async {
                            final query = val.trim().toLowerCase();
                            if (query.isEmpty) {
                              setDialogState(() => results = []);
                              return;
                            }
                            setDialogState(() => isLoading = true);
                            final snap =
                                await _fs
                                    .collection('groups')
                                    .where('isPublic', isEqualTo: true)
                                    .get();
                            final found = <Map<String, dynamic>>[];
                            for (final doc in snap.docs) {
                              final data = doc.data();
                              final name =
                                  (data['name'] ?? '').toString().toLowerCase();
                              if (name.contains(query)) {
                                found.add({'id': doc.id, ...data});
                              }
                            }
                            setDialogState(() {
                              results = found;
                              isLoading = false;
                            });
                          },
                        ),
                        const SizedBox(height: 16),
                        if (isLoading)
                          const Center(child: CircularProgressIndicator()),
                        if (results.isNotEmpty)
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxHeight: 250),
                            child: ListView.builder(
                              shrinkWrap: true,
                              itemCount: results.length,
                              itemBuilder: (ctx, i) {
                                final g = results[i];
                                return ListTile(
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  contentPadding: EdgeInsets.zero,
                                  title: Text(g['name']),
                                  subtitle: Text(
                                    '${g['memberCount'] ?? 0} members',
                                  ),
                                  trailing: FilledButton(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: themeColor,
                                    ),
                                    onPressed: () {
                                      _joinGroup(
                                        g['id'],
                                        isPublic: g['isPublic'] == true,
                                      );
                                      Navigator.pop(dialogCtx);
                                    },
                                    child: const Text('Join'),
                                  ),
                                );
                              },
                            ),
                          ),
                        const SizedBox(height: 20),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            TextButton(
                              onPressed: () => Navigator.pop(dialogCtx),
                              child: const Text('Close'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
          ),
    );
  }

  InputDecoration _getDialogInputDecoration(
    bool isLight,
    String label,
    Color themeColor, {
    Widget? prefixIcon,
  }) {
    return InputDecoration(
      hintText: label, // Use hintText instead of labelText
      floatingLabelBehavior: FloatingLabelBehavior.never, // Make hint disappear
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

  void _refresh() {
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final themeColor = isLight ? Colors.teal[900] : Colors.teal[100];

    return Scaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              24,
              8,
              24,
              0,
            ), // Adjust padding if needed
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center, // Center the tabs
              children: [
                _tab('My Groups', 'mine', themeColor),
                const SizedBox(width: 8),
                _tab('Discover', 'discover', themeColor),
              ],
            ),
          ),
          if (_activeTab == 'discover')
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
              child: TextField(
                focusNode: _discoverFocusNode,
                textAlign:
                    _discoverFocused || _searchQuery.isNotEmpty
                        ? TextAlign.start
                        : TextAlign.center,
                onChanged: (val) => setState(() => _searchQuery = val),
                decoration: _getDialogInputDecoration(
                  isLight,
                  '',
                  themeColor!,
                  prefixIcon: const Icon(Symbols.search),
                ),
              ),
            ),
          const SizedBox(height: 8),
          Expanded(
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future:
                  _activeTab == 'mine' ? _myGroupsFuture : _fetchPublicGroups(),
              builder: (context, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return const _ListSkeleton();
                }
                final groups = snap.data ?? [];
                if (groups.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Symbols.groups, size: 72, color: Colors.grey[300]),
                        const SizedBox(height: 16),
                        Text(
                          _activeTab == 'mine'
                              ? 'No groups yet'
                              : 'No groups found',
                          style: TextStyle(
                            color: Colors.grey[500],
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _activeTab == 'mine'
                              ? 'Join a group from the Discover tab\nor create your own.'
                              : 'Try searching for a group\nor create a new one.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.grey[400],
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 124),
                  itemCount: groups.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 0),
                  itemBuilder: (_, i) {
                    final g = groups[i];
                    final avatarUrl = g['avatarUrl']?.toString() ?? '';

                    return ListTile(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 4,
                      ),
                      onTap:
                          () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder:
                                  (_) => GroupDetailsPage(groupId: g['id']),
                            ),
                          ),
                      leading: CircleAvatar(
                        radius: 28,
                        backgroundColor: themeColor?.withOpacity(0.1),
                        backgroundImage:
                            avatarUrl.isNotEmpty
                                ? NetworkImage(avatarUrl)
                                : null,
                        child:
                            avatarUrl.isEmpty
                                ? Text(
                                  (g['name'] ?? '?')
                                      .toString()
                                      .substring(0, 1)
                                      .toUpperCase(),
                                  style: TextStyle(
                                    color: themeColor,
                                    fontSize: 18,
                                  ),
                                )
                                : null,
                      ),
                      title: Text(g['name'] ?? ''),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if ((g['description'] ?? '').toString().isNotEmpty)
                            Text(
                              (g['description'] ?? '').toString(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.grey[600],
                                fontSize: 13,
                              ),
                            ),
                          Text(
                            '${g['memberCount'] ?? 0} members',
                            style: TextStyle(
                              color: Colors.grey[600],
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                      isThreeLine:
                          (g['description'] ?? '').toString().isNotEmpty,
                      trailing:
                          _activeTab == 'mine'
                              ? null
                              : _joinedGroupIds.contains(g['id'])
                              ? FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: themeColor?.withOpacity(0.4),
                                ),
                                onPressed: null,
                                icon: const Icon(Symbols.check, size: 16),
                                label: const Text('Joined'),
                              )
                              : _pendingGroupIds.contains(g['id'])
                              ? FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: themeColor?.withOpacity(0.4),
                                ),
                                onPressed: null,
                                icon: const Icon(Symbols.check, size: 16),
                                label: const Text('Request Sent'),
                              )
                              : FilledButton(
                                style: FilledButton.styleFrom(
                                  backgroundColor: themeColor,
                                ),
                                onPressed: () {
                                  _joinGroup(
                                    g['id'],
                                    isPublic: g['isPublic'] == true,
                                  );
                                  setState(() => _pendingGroupIds.add(g['id']));
                                },
                                child: const Text('Join'),
                              ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _tab(String label, String value, Color? themeColor) {
    final isSelected = _activeTab == value;
    if (isSelected) {
      return FilledButton(
        onPressed: () {},
        style: FilledButton.styleFrom(backgroundColor: themeColor),
        child: Text(label),
      );
    }
    return TextButton(
      onPressed: () => setState(() => _activeTab = value),
      child: Text(label),
    );
  }
}

// ─── List skeleton loader ─────────────────────────────────────────────────────

class _ListSkeleton extends StatefulWidget {
  const _ListSkeleton();
  @override
  State<_ListSkeleton> createState() => _ListSkeletonState();
}

class _ListSkeletonState extends State<_ListSkeleton>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _anim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
    _anim = Tween<double>(begin: 0.3, end: 0.7).animate(_ctrl);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final base = isLight ? Colors.grey[300]! : Colors.grey[800]!;
    return AnimatedBuilder(
      animation: _anim,
      builder: (_, __) {
        final c = base.withOpacity(_anim.value + 0.3);
        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 124),
          itemCount: 6,
          itemBuilder:
              (_, __) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: c,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 140,
                          height: 13,
                          decoration: BoxDecoration(
                            color: c,
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Container(
                          width: 90,
                          height: 11,
                          decoration: BoxDecoration(
                            color: c,
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
        );
      },
    );
  }
}
