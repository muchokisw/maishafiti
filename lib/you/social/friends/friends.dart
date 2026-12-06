import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../../../services/notification_service.dart';
import '../profile/user_profile.dart';

/// Fire-and-forget helper — writes a notification document.
Future<void> _writeNotif({
  required String toUid,
  required String fromUid,
  required String type,
  required String title,
  String body = '',
  Map<String, dynamic> payload = const {},
}) async {
  if (toUid.isEmpty || fromUid.isEmpty || toUid == fromUid) return;
  try {
    await FirebaseFirestore.instance
        .collection('notifications')
        .doc(toUid)
        .collection('items')
        .add({
          'type': type,
          'title': title,
          'body': body,
          'fromUserId': fromUid,
          'read': false,
          'createdAt': DateTime.now().millisecondsSinceEpoch,
          'payload': payload,
        });
  } catch (_) {}
}

class FriendsPage extends StatefulWidget {
  const FriendsPage({super.key});

  @override
  State<FriendsPage> createState() => FriendsPageState();
}

class FriendsPageState extends State<FriendsPage> {
  final _fs = FirebaseFirestore.instance;
  String _activeTab = 'friends'; // 'friends' | 'requests' | 'discover'

  Future<List<Map<String, dynamic>>>? _friendsFuture;
  Future<List<Map<String, dynamic>>>? _requestsFuture;

  // Discover tab
  final _discoverSearchCtrl = TextEditingController();
  final _discoverFocusNode = FocusNode();
  bool _discoverFocused = false;
  List<Map<String, dynamic>> _allUsers = [];
  List<Map<String, dynamic>> _discoverResults = [];
  bool _allUsersLoading = false;
  bool _allUsersLoaded = false;
  final Set<String> _sentRequestUids = {};
  final Set<String> _friendUids = {};

  @override
  void initState() {
    super.initState();
    _refresh();
    _discoverFocusNode.addListener(() {
      setState(() => _discoverFocused = _discoverFocusNode.hasFocus);
    });
  }

  @override
  void dispose() {
    _discoverSearchCtrl.dispose();
    _discoverFocusNode.dispose();
    super.dispose();
  }

  void _refresh() {
    setState(() {
      _friendsFuture = _fetchFriends();
      _requestsFuture = _fetchRequests();
    });
  }

  Future<void> _loadAllUsers() async {
    if (_allUsersLoaded) return;
    setState(() => _allUsersLoading = true);
    final usersSnap =
        await FirebaseFirestore.instance.collection('users').get();
    final socialSnap =
        await FirebaseFirestore.instance.collection('socialUsers').get();
    final sentSnap =
        await _fs
            .collection('friendRequests')
            .where('fromUserId', isEqualTo: _uid)
            .get();
    final friendsSnap =
        await _fs.collection('friends').doc(_uid).collection('list').get();
    final usersAll = Map<String, dynamic>.fromEntries(
      usersSnap.docs.map((d) => MapEntry(d.id, d.data())),
    );
    final socialAll = Map<String, dynamic>.fromEntries(
      socialSnap.docs.map((d) => MapEntry(d.id, d.data())),
    );
    // Find all uids where current user has already sent a request
    final sent =
        sentSnap.docs
            .map((d) => d.data()['toUserId']?.toString() ?? '')
            .where((s) => s.isNotEmpty)
            .toSet();
    final friends = friendsSnap.docs.map((d) => d.id).toSet();
    final found = <Map<String, dynamic>>[];
    for (final entry in usersAll.entries) {
      if (entry.key == _uid) continue;
      final userData = Map<String, dynamic>.from(entry.value as Map);
      final social =
          socialAll[entry.key] is Map
              ? Map<String, dynamic>.from(socialAll[entry.key] as Map)
              : <String, dynamic>{};
      final displayName =
          (userData['displayName'] ?? social['displayName'] ?? '')
              .toString()
              .trim();
      if (displayName.isEmpty) continue;
      found.add({
        'uid': entry.key,
        'displayName': displayName,
        'username': social['username'],
        'photoUrl': social['avatarUrl'] ?? userData['photoUrl'],
      });
    }
    if (mounted) {
      setState(() {
        _allUsers = found;
        _sentRequestUids.addAll(sent);
        _friendUids.addAll(friends);
        _allUsersLoading = false;
        _allUsersLoaded = true;
      });
    }
  }

  String get _uid => FirebaseAuth.instance.currentUser?.uid ?? '';

  // ── Fetch ──────────────────────────────────────────────────────────────
  Future<List<Map<String, dynamic>>> _fetchFriends() async {
    final snap =
        await _fs.collection('friends').doc(_uid).collection('list').get();
    if (snap.docs.isEmpty) return [];
    final friends = <Map<String, dynamic>>[];
    for (final doc in snap.docs) {
      final friendId = doc.id;
      final socialSnap =
          await FirebaseFirestore.instance
              .collection('socialUsers')
              .doc(friendId)
              .get();
      final usersSnap =
          await FirebaseFirestore.instance
              .collection('users')
              .doc(friendId)
              .get();
      final social = socialSnap.data() ?? <String, dynamic>{};
      final userData = usersSnap.data() ?? <String, dynamic>{};
      if (social.isNotEmpty || userData.isNotEmpty) {
        friends.add({
          'uid': friendId,
          'displayName':
              userData['displayName'] ?? social['displayName'] ?? 'User',
          'username': social['username'],
          'avatarUrl': social['avatarUrl'] ?? userData['photoUrl'],
        });
      }
    }
    return friends;
  }

  Future<List<Map<String, dynamic>>> _fetchRequests() async {
    final snap =
        await _fs
            .collection('friendRequests')
            .where('toUserId', isEqualTo: _uid)
            .where('status', isEqualTo: 'pending')
            .get();
    if (snap.docs.isEmpty) return [];
    final requests = <Map<String, dynamic>>[];
    for (final doc in snap.docs) {
      final fromUid = doc.data()['fromUserId']?.toString() ?? '';
      if (fromUid.isEmpty) continue;
      final socialSnap =
          await FirebaseFirestore.instance
              .collection('socialUsers')
              .doc(fromUid)
              .get();
      final usersSnap =
          await FirebaseFirestore.instance
              .collection('users')
              .doc(fromUid)
              .get();
      final social = socialSnap.data() ?? <String, dynamic>{};
      final userData = usersSnap.data() ?? <String, dynamic>{};
      requests.add({
        'uid': fromUid,
        'displayName':
            userData['displayName'] ?? social['displayName'] ?? 'User',
        'username': social['username'],
        'avatarUrl': social['avatarUrl'] ?? userData['photoUrl'],
      });
    }
    return requests;
  }

  // ── Actions ────────────────────────────────────────────────────────────
  Future<void> _acceptRequest(String fromUid) async {
    // Add to both users' friends list
    final now = DateTime.now().millisecondsSinceEpoch;
    await Future.wait([
      _fs.collection('friends').doc(_uid).collection('list').doc(fromUid).set({
        'since': now,
      }),
      _fs.collection('friends').doc(fromUid).collection('list').doc(_uid).set({
        'since': now,
      }),
      _fs.collection('friendRequests').doc('${_uid}_$fromUid').delete(),
    ]);
    _writeNotif(
      toUid: fromUid,
      fromUid: _uid,
      type: 'friend_accept',
      title:
          '${FirebaseAuth.instance.currentUser?.displayName ?? 'Someone'} accepted your friend request',
    );
    _refresh();
  }

  Future<void> _declineRequest(String fromUid) async {
    await _fs.collection('friendRequests').doc('${_uid}_$fromUid').delete();
    _refresh();
  }

  Future<void> _searchUsersDiscover(String val) async {
    final query = val.trim().toLowerCase();
    if (query.isEmpty) {
      setState(() => _discoverResults = []);
      return;
    }
    final filtered =
        _allUsers.where((u) {
          final name = (u['displayName'] ?? '').toString().toLowerCase();
          final username = (u['username'] ?? '').toString().toLowerCase();
          return name.contains(query) || username.contains(query);
        }).toList();
    setState(() => _discoverResults = filtered);
  }

  // ── Search ─────────────────────────────────────────────────────────────
  Future<void> showSearchDialog(BuildContext context) async {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final themeColor = isLight ? Colors.teal[900]! : Colors.teal[100]!;
    final controller = TextEditingController();
    List<Map<String, dynamic>> results = [];
    bool searched = false;
    bool isLoading = false;

    await showDialog(
      context: context,
      builder:
          (ctx) => StatefulBuilder(
            builder:
                (ctx, setDialogState) => Dialog(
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
                        Padding(
                          padding: const EdgeInsets.only(left: 8, bottom: 20),
                          child: Text(
                            'Find People',
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              color: themeColor,
                            ),
                          ),
                        ),
                        TextField(
                          controller: controller,
                          autofocus: true,
                          decoration: InputDecoration(
                            hintText: 'Name, username or email',
                            prefixIcon: Icon(Symbols.search, color: themeColor),
                            filled: true,
                            fillColor:
                                isLight ? Colors.grey[100] : Colors.grey[800],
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
                              borderSide: BorderSide(
                                color: themeColor,
                                width: 2,
                              ),
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              vertical: 16,
                              horizontal: 20,
                            ),
                          ),
                          onChanged: (val) async {
                            final query = val.trim().toLowerCase();
                            if (query.isEmpty) {
                              setDialogState(() {
                                results = [];
                                searched = false;
                                isLoading = false;
                              });
                              return;
                            }

                            setDialogState(() => isLoading = true);

                            // 1. Fetch socialUsers (for username)
                            final socialSnap =
                                await FirebaseFirestore.instance
                                    .collection('socialUsers')
                                    .get();
                            // 2. Fetch users (for email and displayName)
                            final usersSnap =
                                await FirebaseFirestore.instance
                                    .collection('users')
                                    .get();

                            // Ensure current input matches the query we just fetched for
                            if (controller.text.trim().toLowerCase() != query) {
                              return;
                            }

                            final socialAll = Map<String, dynamic>.fromEntries(
                              socialSnap.docs.map(
                                (d) => MapEntry(d.id, d.data()),
                              ),
                            );
                            final usersAll = Map<String, dynamic>.fromEntries(
                              usersSnap.docs.map(
                                (d) => MapEntry(d.id, d.data()),
                              ),
                            );

                            final found = <Map<String, dynamic>>[];
                            final seenUids = <String>{_uid};

                            // Search in socialUsers
                            for (final entry in socialAll.entries) {
                              if (seenUids.contains(entry.key)) continue;
                              final data = Map<String, dynamic>.from(
                                entry.value as Map,
                              );
                              final username =
                                  (data['username'] ?? '')
                                      .toString()
                                      .toLowerCase();
                              final displayName =
                                  (data['displayName'] ?? '')
                                      .toString()
                                      .toLowerCase();

                              if (username.contains(query) ||
                                  displayName.contains(query)) {
                                seenUids.add(entry.key);
                                found.add({
                                  'uid': entry.key,
                                  'username': data['username'],
                                  'displayName': data['displayName'] ?? 'User',
                                  'photoUrl':
                                      data['avatarUrl'] ??
                                      (usersAll[entry.key] is Map
                                          ? usersAll[entry.key]['photoUrl']
                                          : null),
                                  'email':
                                      usersAll[entry.key] is Map
                                          ? usersAll[entry.key]['email']
                                          : '',
                                });
                              }
                            }

                            // Search in users (email and extra displayNames)
                            for (final entry in usersAll.entries) {
                              if (seenUids.contains(entry.key)) continue;
                              final data = Map<String, dynamic>.from(
                                entry.value as Map,
                              );
                              final email =
                                  (data['email'] ?? '')
                                      .toString()
                                      .toLowerCase();
                              final displayName =
                                  (data['displayName'] ?? '')
                                      .toString()
                                      .toLowerCase();

                              if (email.contains(query) ||
                                  displayName.contains(query)) {
                                seenUids.add(entry.key);
                                found.add({
                                  'uid': entry.key,
                                  'username':
                                      socialAll[entry.key] is Map
                                          ? socialAll[entry.key]['username']
                                          : null,
                                  'displayName': data['displayName'] ?? 'User',
                                  'photoUrl': data['photoUrl'],
                                  'email': data['email'],
                                });
                              }
                            }

                            setDialogState(() {
                              results = found;
                              searched = true;
                              isLoading = false;
                            });
                          },
                        ),
                        const SizedBox(height: 16),
                        if (isLoading)
                          const Center(
                            child: Padding(
                              padding: EdgeInsets.all(20),
                              child: CircularProgressIndicator(),
                            ),
                          ),
                        if (searched && results.isEmpty && !isLoading)
                          const Center(
                            child: Padding(
                              padding: EdgeInsets.all(20),
                              child: Text('No users found.'),
                            ),
                          ),
                        if (results.isNotEmpty && !isLoading)
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxHeight: 300),
                            child: ListView.separated(
                              shrinkWrap: true,
                              itemCount: results.length,
                              separatorBuilder:
                                  (_, __) =>
                                      const Divider(height: 1, indent: 64),
                              itemBuilder: (_, i) {
                                final u = results[i];
                                final initial =
                                    (u['displayName'] ?? '?')
                                        .toString()
                                        .substring(0, 1)
                                        .toUpperCase();
                                final username =
                                    u['username'] != null
                                        ? '@${u['username']}'
                                        : (u['email'] ?? '');

                                return ListTile(
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                  ),
                                  leading: CircleAvatar(
                                    backgroundColor: themeColor.withOpacity(
                                      0.1,
                                    ),
                                    child:
                                        u['photoUrl'] != null &&
                                                u['photoUrl']
                                                    .toString()
                                                    .isNotEmpty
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
                                  title: Text(
                                    u['displayName'] ?? 'User',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  subtitle: Text(
                                    username,
                                    style: TextStyle(
                                      color: Colors.grey[600],
                                      fontSize: 13,
                                    ),
                                  ),
                                  trailing: IconButton(
                                    icon: Icon(
                                      Symbols.person_add,
                                      color: themeColor,
                                    ),
                                    onPressed: () async {
                                      await _fs
                                          .collection('friendRequests')
                                          .doc('${u['uid']}_$_uid')
                                          .set({
                                            'toUserId': u['uid'],
                                            'fromUserId': _uid,
                                            'sentAt':
                                                DateTime.now()
                                                    .millisecondsSinceEpoch,
                                            'status': 'pending',
                                          });
                                      _writeNotif(
                                        toUid: u['uid'],
                                        fromUid: _uid,
                                        type: 'friend_request',
                                        title:
                                            '${FirebaseAuth.instance.currentUser?.displayName ?? 'Someone'} wants to be friends',
                                      );
                                      Navigator.pop(ctx);
                                      NotificationService.showTopFlushbar(
                                        "Friend request sent to ${u['displayName']}",
                                      );
                                    },
                                  ),
                                );
                              },
                            ),
                          ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            TextButton(
                              onPressed: () => Navigator.pop(ctx),
                              child: Text(
                                'Close',
                                style: TextStyle(color: Colors.grey[600]),
                              ),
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

  // ── Build ──────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final themeColor = isLight ? Colors.teal[900] : Colors.teal[100];

    return Scaffold(
      body: Column(
        children: [
          // Tab selector
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _tab('Friends', 'friends', themeColor),
                const SizedBox(width: 8),
                _tab('Requests', 'requests', themeColor),
                const SizedBox(width: 8),
                _tab('Discover', 'discover', themeColor),
              ],
            ),
          ),
          if (_activeTab == 'discover') ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
              child: TextField(
                controller: _discoverSearchCtrl,
                focusNode: _discoverFocusNode,
                textAlign:
                    _discoverFocused || _discoverSearchCtrl.text.isNotEmpty
                        ? TextAlign.start
                        : TextAlign.center,
                onChanged: _searchUsersDiscover,
                decoration: InputDecoration(
                  hintText: null,
                  prefixIcon: Icon(Symbols.search, color: themeColor),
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
                    borderSide: BorderSide(color: themeColor!, width: 2),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    vertical: 16,
                    horizontal: 20,
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 8),
          Expanded(
            child:
                _activeTab == 'friends'
                    ? _FriendsList(
                      future: _friendsFuture!,
                      themeColor: themeColor,
                    )
                    : _activeTab == 'requests'
                    ? _RequestsList(
                      future: _requestsFuture!,
                      themeColor: themeColor,
                      onAccept: _acceptRequest,
                      onDecline: _declineRequest,
                    )
                    : _DiscoverList(
                      allUsers: _allUsers,
                      filteredResults: _discoverResults,
                      isLoading: _allUsersLoading,
                      searchQuery: _discoverSearchCtrl.text,
                      themeColor: themeColor,
                      currentUid: _uid,
                      sentRequestUids: _sentRequestUids,
                      friendUids: _friendUids,
                      onRequestSent:
                          (uid) => setState(() => _sentRequestUids.add(uid)),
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
      onPressed: () {
        setState(() => _activeTab = value);
        if (value == 'discover') _loadAllUsers();
      },
      child: Text(label),
    );
  }
}

// ── Friends List ───────────────────────────────────────────────────────────
class _FriendsList extends StatelessWidget {
  final Future<List<Map<String, dynamic>>> future;
  final Color? themeColor;

  const _FriendsList({required this.future, required this.themeColor});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: future,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const _ListSkeleton();
        }
        final friends = snap.data ?? [];
        if (friends.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Symbols.group, size: 72, color: Colors.grey[300]),
                const SizedBox(height: 16),
                Text(
                  'No friends yet',
                  style: TextStyle(
                    color: Colors.grey[500],
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Search the Discover tab to connect\nwith people on Maishafiti.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey[400], fontSize: 14),
                ),
              ],
            ),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 124),
          itemCount: friends.length,
          separatorBuilder: (_, __) => const SizedBox(height: 0),
          itemBuilder: (_, i) {
            final u = friends[i];
            final avatarUrl =
                u['avatarUrl']?.toString() ?? u['photoUrl']?.toString() ?? '';
            final displayName = (u['displayName'] ?? '').toString();
            final initial =
                displayName.isNotEmpty ? displayName[0].toUpperCase() : '?';
            final isLight = Theme.of(context).brightness == Brightness.light;
            final textColor = isLight ? Colors.white : Colors.black;
            return ListTile(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              onTap:
                  () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => UserProfilePage(userId: u['uid']),
                    ),
                  ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 24,
                vertical: 4,
              ),
              leading: CircleAvatar(
                radius: 28,
                backgroundColor: themeColor,
                backgroundImage:
                    avatarUrl.isNotEmpty ? NetworkImage(avatarUrl) : null,
                child:
                    avatarUrl.isEmpty
                        ? Text(
                          initial,
                          style: TextStyle(
                            color: textColor,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        )
                        : null,
              ),
              title: Text(
                displayName.isNotEmpty ? displayName : 'User',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle:
                  u['username'] != null
                      ? Text(
                        u['username'],
                        style: TextStyle(color: Colors.grey[600], fontSize: 13),
                      )
                      : null,
            );
          },
        );
      },
    );
  }
}

// ── Requests List ──────────────────────────────────────────────────────────
class _RequestsList extends StatelessWidget {
  final Future<List<Map<String, dynamic>>> future;
  final Color? themeColor;
  final void Function(String uid) onAccept;
  final void Function(String uid) onDecline;

  const _RequestsList({
    required this.future,
    required this.themeColor,
    required this.onAccept,
    required this.onDecline,
  });

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: future,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const _ListSkeleton();
        }
        final requests = snap.data ?? [];
        if (requests.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Symbols.mark_email_unread,
                  size: 72,
                  color: Colors.grey[300],
                ),
                const SizedBox(height: 16),
                Text(
                  'No pending requests',
                  style: TextStyle(
                    color: Colors.grey[500],
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'When someone sends you a friend\nrequest it will appear here.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey[400], fontSize: 14),
                ),
              ],
            ),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 124),
          itemCount: requests.length,
          separatorBuilder: (_, __) => const SizedBox(height: 0),
          itemBuilder: (_, i) {
            final u = requests[i];
            final avatarUrl =
                u['avatarUrl']?.toString() ?? u['photoUrl']?.toString() ?? '';
            final displayName = (u['displayName'] ?? '').toString();
            final initial =
                displayName.isNotEmpty ? displayName[0].toUpperCase() : '?';
            final isLight = Theme.of(context).brightness == Brightness.light;
            final textColor = isLight ? Colors.white : Colors.black;
            return ListTile(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              onTap:
                  () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => UserProfilePage(userId: u['uid']),
                    ),
                  ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 24,
                vertical: 4,
              ),
              leading: CircleAvatar(
                radius: 28,
                backgroundColor: themeColor,
                backgroundImage:
                    avatarUrl.isNotEmpty ? NetworkImage(avatarUrl) : null,
                child:
                    avatarUrl.isEmpty
                        ? Text(
                          initial,
                          style: TextStyle(
                            color: textColor,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        )
                        : null,
              ),
              title: Text(
                displayName.isNotEmpty ? displayName : 'User',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle:
                  u['username'] != null
                      ? Text(
                        u['username'],
                        style: TextStyle(color: Colors.grey[600], fontSize: 13),
                      )
                      : null,
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: Icon(
                      Symbols.check_circle,
                      color: themeColor,
                      fill: 1,
                    ),
                    onPressed: () => onAccept(u['uid']),
                  ),
                  IconButton(
                    icon: const Icon(
                      Symbols.cancel,
                      color: Colors.grey,
                      fill: 1,
                    ),
                    onPressed: () => onDecline(u['uid']),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

// ── Discover List ──────────────────────────────────────────────────────────
class _DiscoverList extends StatelessWidget {
  final List<Map<String, dynamic>> allUsers;
  final List<Map<String, dynamic>> filteredResults;
  final bool isLoading;
  final String searchQuery;
  final Color? themeColor;
  final String currentUid;
  final Set<String> sentRequestUids;
  final Set<String> friendUids;
  final void Function(String uid) onRequestSent;

  const _DiscoverList({
    required this.allUsers,
    required this.filteredResults,
    required this.isLoading,
    required this.searchQuery,
    required this.themeColor,
    required this.currentUid,
    required this.sentRequestUids,
    required this.friendUids,
    required this.onRequestSent,
  });

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    final users =
        (searchQuery.trim().isEmpty ? allUsers : filteredResults).toList();
    if (users.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Symbols.person_search, size: 72, color: Colors.grey[300]),
            const SizedBox(height: 16),
            Text(
              searchQuery.trim().isNotEmpty
                  ? 'No users found'
                  : 'No one here yet',
              style: TextStyle(
                color: Colors.grey[500],
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              searchQuery.trim().isNotEmpty
                  ? 'Try a different name or username.'
                  : 'Users will appear here\nonce they join Maishafiti.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey[400], fontSize: 14),
            ),
          ],
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 124),
      itemCount: users.length,
      separatorBuilder: (_, __) => const SizedBox(height: 0),
      itemBuilder: (_, i) {
        final u = users[i];
        final avatarUrl = u['photoUrl']?.toString() ?? '';
        final displayName = (u['displayName'] ?? '').toString();
        final initial =
            displayName.isNotEmpty ? displayName[0].toUpperCase() : '?';
        final isLight = Theme.of(context).brightness == Brightness.light;
        final textColor = isLight ? Colors.white : Colors.black;
        return ListTile(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          onTap:
              () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => UserProfilePage(userId: u['uid']),
                ),
              ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 24,
            vertical: 4,
          ),
          leading: CircleAvatar(
            radius: 28,
            backgroundColor: themeColor,
            backgroundImage:
                avatarUrl.isNotEmpty ? NetworkImage(avatarUrl) : null,
            child:
                avatarUrl.isEmpty
                    ? Text(
                      initial,
                      style: TextStyle(
                        color: textColor,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    )
                    : null,
          ),
          title: Text(
            displayName.isNotEmpty ? displayName : 'User',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          subtitle:
              u['username'] != null
                  ? Text(
                    u['username'],
                    style: TextStyle(color: Colors.grey[600], fontSize: 13),
                  )
                  : null,
          trailing:
              friendUids.contains(u['uid'])
                  ? FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: themeColor?.withOpacity(0.4),
                    ),
                    onPressed: null,
                    icon: const Icon(Symbols.check, size: 16),
                    label: const Text('Friends'),
                  )
                  : sentRequestUids.contains(u['uid'])
                  ? FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: themeColor?.withOpacity(0.4),
                    ),
                    onPressed: null,
                    icon: const Icon(Symbols.check, size: 16),
                    label: const Text('Request Sent'),
                  )
                  : FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: themeColor),
                    onPressed: () async {
                      await FirebaseFirestore.instance
                          .collection('friendRequests')
                          .doc('${u['uid']}_$currentUid')
                          .set({
                            'toUserId': u['uid'],
                            'fromUserId': currentUid,
                            'sentAt': DateTime.now().millisecondsSinceEpoch,
                            'status': 'pending',
                          });
                      _writeNotif(
                        toUid: u['uid'],
                        fromUid: currentUid,
                        type: 'friend_request',
                        title:
                            '${FirebaseAuth.instance.currentUser?.displayName ?? 'Someone'} wants to be friends',
                      );
                      onRequestSent(u['uid']);
                      if (context.mounted) {
                        NotificationService.showTopFlushbar(
                          'Friend request sent to $displayName',
                        );
                      }
                    },
                    child: const Text('Add'),
                  ),
        );
      },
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
