import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../../../services/theme_notifier.dart';
import '../profile/user_profile.dart';

class GroupDetailsPage extends StatefulWidget {
  final String groupId;

  const GroupDetailsPage({super.key, required this.groupId});

  @override
  State<GroupDetailsPage> createState() => _GroupDetailsPageState();
}

class _GroupDetailsPageState extends State<GroupDetailsPage> {
  final _fs = FirebaseFirestore.instance;

  String get _uid => FirebaseAuth.instance.currentUser?.uid ?? '';

  Map<String, dynamic>? _group;
  List<Map<String, dynamic>> _members = [];
  List<Map<String, dynamic>> _pendingRequests = [];
  bool _isAdmin = false;
  bool _isMember = false;
  bool _isPending = false;
  bool _loading = true;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);

    final groupSnap = await _fs.collection('groups').doc(widget.groupId).get();
    if (!mounted) return;

    if (!groupSnap.exists) {
      setState(() => _loading = false);
      return;
    }

    final groupData = {'id': widget.groupId, ...groupSnap.data()!};

    final membersSnap =
        await _fs
            .collection('groupMembers')
            .where('groupId', isEqualTo: widget.groupId)
            .get();

    final members = <Map<String, dynamic>>[];
    final pending = <Map<String, dynamic>>[];
    bool isAdmin = false;
    bool isMember = false;
    bool isPending = false;

    for (final doc in membersSnap.docs) {
      final data = doc.data();
      final userId = data['userId']?.toString() ?? '';
      if (userId.isEmpty) continue;

      if (userId == _uid && data['role'] == 'admin') {
        isAdmin = true;
      }

      final userSnap =
          await FirebaseFirestore.instance
              .collection('users')
              .doc(userId)
              .get();
      final userMap = userSnap.data() ?? <String, dynamic>{};
      final socialSnap =
          await FirebaseFirestore.instance
              .collection('socialUsers')
              .doc(userId)
              .get();
      final socialMap = socialSnap.data() ?? <String, dynamic>{};

      final displayName =
          (userMap['displayName'] ?? socialMap['displayName'] ?? 'User')
              .toString();
      final username =
          socialMap['username']?.toString() ??
          displayName.toLowerCase().replaceAll(' ', '');
      final photoUrl =
          (userMap['photoUrl']?.toString() ?? '').isNotEmpty
              ? userMap['photoUrl'].toString()
              : (socialMap['avatarUrl']?.toString() ?? '');

      final memberEntry = {
        'uid': userId,
        'role': data['role'] ?? 'member',
        'isActive': data['isActive'],
        'displayName': displayName,
        'username': username,
        'photoUrl': photoUrl,
      };

      final isActive = data['isActive'];
      if (isActive == false) {
        pending.add(memberEntry);
        if (userId == _uid) isPending = true;
      } else {
        members.add(memberEntry);
        if (userId == _uid) isMember = true;
      }
    }

    if (!mounted) return;
    setState(() {
      _group = groupData;
      _members = members;
      _pendingRequests = pending;
      _isAdmin = isAdmin;
      _isMember = isMember;
      _isPending = isPending;
      _loading = false;
    });
  }

  Future<void> _joinGroup() async {
    final isPublic = _group?['isPublic'] == true;
    final now = DateTime.now().millisecondsSinceEpoch;
    if (isPublic) {
      await _fs.collection('groupMembers').doc('${widget.groupId}_$_uid').set({
        'groupId': widget.groupId,
        'userId': _uid,
        'joinedAt': now,
        'role': 'member',
        'isActive': true,
      });
      await _fs.collection('groups').doc(widget.groupId).update({
        'memberCount': FieldValue.increment(1),
      });
      if (mounted) setState(() => _isMember = true);
    } else {
      await _fs.collection('groupMembers').doc('${widget.groupId}_$_uid').set({
        'groupId': widget.groupId,
        'userId': _uid,
        'requestedAt': now,
        'role': 'member',
        'isActive': false,
      });
      if (mounted) setState(() => _isPending = true);
    }
  }

  Future<void> _acceptRequest(String userId) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await _fs
        .collection('groupMembers')
        .doc('${widget.groupId}_$userId')
        .update({'isActive': true, 'joinedAt': now});
    await _fs.collection('groups').doc(widget.groupId).update({
      'memberCount': FieldValue.increment(1),
    });
    _loadData();
  }

  Future<void> _rejectRequest(String userId) async {
    await _fs
        .collection('groupMembers')
        .doc('${widget.groupId}_$userId')
        .delete();
    _loadData();
  }

  AppBar _buildAppBar(BuildContext context, Color themeColor) {
    return AppBar(
      leading: IconButton(
        icon: Icon(Icons.arrow_back_ios, color: themeColor),
        onPressed: () => Navigator.of(context).pop(),
      ),
      title: null,
      centerTitle: true,
      toolbarHeight: 72,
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
              tooltip: 'Toggle theme',
              icon: Icon(
                currentIsLight ? Icons.brightness_4 : Icons.brightness_6,
                color: themeColor,
              ),
              onPressed: ThemeNotifier.toggleTheme,
            );
          },
        ),
        const SizedBox(width: 16),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final themeColor = isLight ? Colors.teal[900]! : Colors.teal[100]!;

    if (_loading) {
      return Scaffold(
        appBar: _buildAppBar(context, themeColor),
        body: _GroupDetailsSkeleton(isLight: isLight),
      );
    }

    if (_group == null) {
      return Scaffold(
        appBar: _buildAppBar(context, themeColor),
        body: const Center(child: Text('Group not found.')),
      );
    }

    final avatarUrl = _group!['avatarUrl']?.toString() ?? '';
    final name = _group!['name']?.toString() ?? '';
    final bio = _group!['description']?.toString() ?? '';

    final filteredMembers =
        _searchQuery.isEmpty
            ? _members
            : _members.where((m) {
              final q = _searchQuery.toLowerCase();
              return (m['displayName'] ?? '').toString().toLowerCase().contains(
                    q,
                  ) ||
                  (m['username'] ?? '').toString().toLowerCase().contains(q);
            }).toList();

    return Scaffold(
      appBar: _buildAppBar(context, themeColor),
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Column(
              children: [
                const SizedBox(height: 8),
                CircleAvatar(
                  radius: 48,
                  backgroundColor: themeColor.withOpacity(0.1),
                  backgroundImage:
                      avatarUrl.isNotEmpty ? NetworkImage(avatarUrl) : null,
                  child:
                      avatarUrl.isEmpty
                          ? Text(
                            name.isNotEmpty ? name[0].toUpperCase() : '?',
                            style: TextStyle(
                              fontSize: 36,
                              color: themeColor,
                              fontWeight: FontWeight.bold,
                            ),
                          )
                          : null,
                ),
                const SizedBox(height: 12),
                Text(
                  name,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (bio.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 32),
                    child: Text(
                      bio,
                      style: TextStyle(color: Colors.grey[600]),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
                if (!_isAdmin && !_isMember) ...[
                  const SizedBox(height: 16),
                  Center(
                    child:
                        _isPending
                            ? FilledButton.icon(
                              onPressed: null,
                              style: FilledButton.styleFrom(
                                backgroundColor: themeColor.withOpacity(0.4),
                              ),
                              icon: const Icon(Symbols.check, size: 16),
                              label: const Text('Request Sent'),
                            )
                            : FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: themeColor,
                              ),
                              onPressed: _joinGroup,
                              child: const Text('Join Group'),
                            ),
                  ),
                ],
                const SizedBox(height: 16),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: TextField(
                    onChanged: (val) => setState(() => _searchQuery = val),
                    textAlign: TextAlign.center,
                    decoration: InputDecoration(
                      hintText: null,
                      prefixIcon: const Icon(Symbols.search),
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
                      contentPadding: const EdgeInsets.symmetric(
                        vertical: 12,
                        horizontal: 20,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),
          if (_isAdmin && _pendingRequests.isNotEmpty) ...[
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: Text(
                  'Pending Requests',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: themeColor,
                    fontSize: 15,
                  ),
                ),
              ),
            ),
            SliverList(
              delegate: SliverChildBuilderDelegate((ctx, i) {
                final req = _pendingRequests[i];
                final reqName = req['displayName']?.toString() ?? 'User';
                final reqUsername = req['username']?.toString() ?? '';
                final reqPhoto = req['photoUrl']?.toString() ?? '';
                return _buildMemberRow(
                  context: context,
                  isLight: isLight,
                  themeColor: themeColor,
                  uid: req['uid'] ?? '',
                  displayName: reqName,
                  username: reqUsername,
                  photoUrl: reqPhoto,
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: Icon(Symbols.check, color: themeColor),
                        onPressed: () => _acceptRequest(req['uid']),
                      ),
                      IconButton(
                        icon: Icon(Symbols.close, color: Colors.red[400]),
                        onPressed: () => _rejectRequest(req['uid']),
                      ),
                    ],
                  ),
                );
              }, childCount: _pendingRequests.length),
            ),
            const SliverToBoxAdapter(child: Divider()),
          ],
          SliverList(
            delegate: SliverChildBuilderDelegate((ctx, i) {
              final m = filteredMembers[i];
              final mName = m['displayName']?.toString() ?? 'User';
              final mUsername = m['username']?.toString() ?? '';
              final mPhoto = m['photoUrl']?.toString() ?? '';
              final isAdminRole = m['role'] == 'admin';
              return _buildMemberRow(
                context: context,
                isLight: isLight,
                themeColor: themeColor,
                uid: m['uid'] ?? '',
                displayName: mName,
                username: mUsername,
                photoUrl: mPhoto,
                trailing:
                    isAdminRole
                        ? Text(
                          'Admin',
                          style: TextStyle(
                            fontSize: 12,
                            color: themeColor,
                            fontWeight: FontWeight.w600,
                          ),
                        )
                        : null,
              );
            }, childCount: filteredMembers.length),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 32)),
        ],
      ),
    );
  }

  Widget _buildMemberRow({
    required BuildContext context,
    required bool isLight,
    required Color themeColor,
    required String uid,
    required String displayName,
    required String username,
    required String photoUrl,
    Widget? trailing,
  }) {
    final textColor = isLight ? Colors.white : Colors.black;
    final initial = displayName.isNotEmpty ? displayName[0].toUpperCase() : 'U';

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap:
            () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => UserProfilePage(userId: uid)),
            ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
          child: Row(
            children: [
              CircleAvatar(
                radius: 28,
                backgroundColor: themeColor,
                child:
                    photoUrl.isNotEmpty
                        ? ClipOval(
                          child: Image.network(
                            photoUrl,
                            width: 56,
                            height: 56,
                            fit: BoxFit.cover,
                            errorBuilder:
                                (_, __, ___) => Text(
                                  initial,
                                  style: TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                    color: textColor,
                                  ),
                                ),
                          ),
                        )
                        : Text(
                          initial,
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: textColor,
                          ),
                        ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      displayName,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                    Text(
                      username,
                      style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                    ),
                  ],
                ),
              ),
              if (trailing != null) trailing,
            ],
          ),
        ),
      ),
    );
  }
}

// ─── Skeleton ────────────────────────────────────────────────────────────────

class _GroupDetailsSkeleton extends StatefulWidget {
  final bool isLight;
  const _GroupDetailsSkeleton({required this.isLight});
  @override
  State<_GroupDetailsSkeleton> createState() => _GroupDetailsSkeletonState();
}

class _GroupDetailsSkeletonState extends State<_GroupDetailsSkeleton>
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

  Widget _box(double? w, double h, Color c, {double r = 8}) => Container(
    width: w,
    height: h,
    decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(r)),
  );

  @override
  Widget build(BuildContext context) {
    final base = widget.isLight ? Colors.grey[300]! : Colors.grey[800]!;
    return AnimatedBuilder(
      animation: _anim,
      builder: (_, __) {
        final c = base.withOpacity(_anim.value + 0.3);
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
          children: [
            // Group avatar
            Center(child: _box(96, 96, c, r: 48)),
            const SizedBox(height: 14),
            // Name
            Center(child: _box(150, 18, c)),
            const SizedBox(height: 8),
            // Bio
            Center(child: _box(220, 12, c)),
            const SizedBox(height: 5),
            Center(child: _box(180, 12, c)),
            const SizedBox(height: 20),
            // Stats row
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                Column(
                  children: [
                    _box(40, 18, c),
                    const SizedBox(height: 5),
                    _box(60, 11, c),
                  ],
                ),
                Column(
                  children: [
                    _box(40, 18, c),
                    const SizedBox(height: 5),
                    _box(60, 11, c),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 24),
            // Members header
            _box(120, 14, c),
            const SizedBox(height: 14),
            // Member rows
            ...List.generate(
              7,
              (_) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  children: [
                    _box(44, 44, c, r: 22),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _box(130, 13, c),
                        const SizedBox(height: 5),
                        _box(80, 11, c),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
