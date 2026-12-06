import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'conversation.dart';

class MessagesPanel extends StatefulWidget {
  const MessagesPanel({super.key});

  @override
  State<MessagesPanel> createState() => _MessagesPanelState();
}

class _MessagesPanelState extends State<MessagesPanel> {
  final String _uid = FirebaseAuth.instance.currentUser?.uid ?? '';

  String _formatTime(int ms) {
    final dt = DateTime.fromMillisecondsSinceEpoch(ms);
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'now';
    if (diff.inHours < 1) return '${diff.inMinutes}m';
    if (diff.inDays < 1) return '${diff.inHours}h';
    if (diff.inDays < 7) return '${diff.inDays}d';
    return '${(diff.inDays / 7).floor()}w';
  }

  Future<void> _startNewConversation(BuildContext context) async {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final themeColor = isLight ? Colors.teal[900]! : Colors.teal[100]!;

    // Fetch friends
    final friendsSnap =
        await FirebaseFirestore.instance
            .collection('friends')
            .doc(_uid)
            .collection('list')
            .get();
    if (friendsSnap.docs.isEmpty) return;
    final friendUids = friendsSnap.docs.map((d) => d.id).toList();

    // Fetch display names
    final futures = friendUids.map((fid) async {
      final u =
          await FirebaseFirestore.instance.collection('users').doc(fid).get();
      final s =
          await FirebaseFirestore.instance
              .collection('socialUsers')
              .doc(fid)
              .get();
      String name = fid;
      String avatar = '';
      final uData = u.data();
      if (uData != null) {
        name = uData['displayName']?.toString() ?? fid;
        avatar = uData['photoUrl']?.toString() ?? '';
      }
      final sData = s.data();
      if (sData != null) {
        name =
            sData['displayName']?.toString().isNotEmpty == true
                ? sData['displayName'].toString()
                : name;
        if (avatar.isEmpty) avatar = sData['avatarUrl']?.toString() ?? '';
      }
      return {'uid': fid, 'name': name, 'avatar': avatar};
    });
    final friends = await Future.wait(futures);
    friends.sort((a, b) => a['name']!.compareTo(b['name']!));

    if (!context.mounted) return;

    String query = '';
    Map<String, String>? selected;

    await showDialog(
      context: context,
      builder:
          (ctx) => StatefulBuilder(
            builder: (ctx, setS) {
              final filtered =
                  friends
                      .where(
                        (f) => (f['name'] ?? '').toLowerCase().contains(
                          query.toLowerCase(),
                        ),
                      )
                      .toList();
              return AlertDialog(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
                title: const Text('New Message'),
                content: SizedBox(
                  width: 320,
                  height: 360,
                  child: Column(
                    children: [
                      TextField(
                        decoration: InputDecoration(
                          hintText: 'Search friends',
                          prefixIcon: Icon(Icons.search, color: themeColor),
                          filled: true,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide.none,
                          ),
                        ),
                        onChanged: (v) => setS(() => query = v),
                      ),
                      const SizedBox(height: 12),
                      Expanded(
                        child: ListView.builder(
                          itemCount: filtered.length,
                          itemBuilder: (_, i) {
                            final f = filtered[i];
                            final isSelected = selected?['uid'] == f['uid'];
                            return ListTile(
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              leading: CircleAvatar(
                                backgroundColor: themeColor,
                                backgroundImage:
                                    (f['avatar'] ?? '').isNotEmpty
                                        ? NetworkImage(f['avatar']!)
                                        : null,
                                child:
                                    (f['avatar'] ?? '').isEmpty
                                        ? Text(
                                          (f['name'] ?? '?')[0].toUpperCase(),
                                          style: TextStyle(
                                            color:
                                                isLight
                                                    ? Colors.white
                                                    : Colors.black,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        )
                                        : null,
                              ),
                              title: Text(f['name'] ?? ''),
                              trailing:
                                  isSelected
                                      ? Icon(
                                        Icons.check_circle,
                                        color: themeColor,
                                      )
                                      : null,
                              onTap: () => setS(() => selected = f),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('Cancel'),
                  ),
                  FilledButton(
                    onPressed:
                        selected == null
                            ? null
                            : () => Navigator.pop(ctx, selected),
                    child: const Text('Open Chat'),
                  ),
                ],
              );
            },
          ),
    ).then((result) {
      if (result != null && context.mounted) {
        final ids = ([_uid, result['uid']!]..sort()).join('_');
        Navigator.push(
          context,
          MaterialPageRoute(
            builder:
                (_) => ConversationPage(
                  conversationId: ids,
                  otherUid: result['uid']!,
                  otherName: result['name']!,
                  otherAvatar: result['avatar'] ?? '',
                ),
          ),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final themeColor = isLight ? Colors.teal[900]! : Colors.teal[100]!;

    return Stack(
      children: [
        StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream:
              FirebaseFirestore.instance
                  .collection('conversations')
                  .doc(_uid)
                  .collection('chats')
                  .orderBy('lastMessageAt', descending: true)
                  .snapshots(),
          builder: (context, snap) {
            if (snap.connectionState == ConnectionState.waiting) {
              return _MessagesSkeleton(isLight: isLight);
            }
            final docs = snap.data?.docs ?? [];
            if (docs.isEmpty) {
              return Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.chat_bubble_outline,
                      size: 72,
                      color: Colors.grey[300],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'No messages yet',
                      style: TextStyle(
                        color: Colors.grey[500],
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Tap the edit button below to start\na conversation with someone.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.grey[400], fontSize: 14),
                    ),
                  ],
                ),
              );
            }

            final convs =
                docs
                    .map((doc) {
                      final m = doc.data();
                      return _Conversation(
                        id: doc.id,
                        otherUid: m['otherUserId']?.toString() ?? '',
                        lastMessage: m['lastMessage']?.toString() ?? '',
                        lastMessageAt: (m['lastMessageAt'] as int?) ?? 0,
                        unreadCount: (m['unreadCount'] as int?) ?? 0,
                      );
                    })
                    .where((c) => c.otherUid.isNotEmpty)
                    .toList();

            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
              itemCount: convs.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (_, i) {
                final conv = convs[i];
                return _ConvTile(
                  conv: conv,
                  uid: _uid,
                  themeColor: themeColor,
                  isLight: isLight,
                  formatTime: _formatTime,
                );
              },
            );
          },
        ),
        Positioned(
          bottom: 24,
          right: 24,
          child: FloatingActionButton(
            heroTag: 'new_message',
            backgroundColor: themeColor,
            foregroundColor: isLight ? Colors.white : Colors.black,
            elevation: 0,
            onPressed: () => _startNewConversation(context),
            child: const Icon(Icons.edit),
          ),
        ),
      ],
    );
  }
}

class _Conversation {
  final String id;
  final String otherUid;
  final String lastMessage;
  final int lastMessageAt;
  final int unreadCount;
  const _Conversation({
    required this.id,
    required this.otherUid,
    required this.lastMessage,
    required this.lastMessageAt,
    required this.unreadCount,
  });
}

class _ConvTile extends StatefulWidget {
  final _Conversation conv;
  final String uid;
  final Color themeColor;
  final bool isLight;
  final String Function(int) formatTime;

  const _ConvTile({
    required this.conv,
    required this.uid,
    required this.themeColor,
    required this.isLight,
    required this.formatTime,
  });

  @override
  State<_ConvTile> createState() => _ConvTileState();
}

class _ConvTileState extends State<_ConvTile> {
  String _name = '';
  String _avatar = '';
  bool _profileLoaded = false;

  @override
  void initState() {
    super.initState();
    _loadOther();
  }

  Future<void> _loadOther() async {
    final uid = widget.conv.otherUid;
    final u =
        await FirebaseFirestore.instance.collection('users').doc(uid).get();
    final s =
        await FirebaseFirestore.instance
            .collection('socialUsers')
            .doc(uid)
            .get();
    String name = uid;
    String avatar = '';
    final uData = u.data();
    if (uData != null) {
      name = uData['displayName']?.toString() ?? uid;
      avatar = uData['photoUrl']?.toString() ?? '';
    }
    final sData = s.data();
    if (sData != null) {
      final sn = sData['displayName']?.toString() ?? '';
      if (sn.isNotEmpty) name = sn;
      if (avatar.isEmpty) avatar = sData['avatarUrl']?.toString() ?? '';
    }
    if (mounted)
      setState(() {
        _name = name;
        _avatar = avatar;
        _profileLoaded = true;
      });
  }

  @override
  Widget build(BuildContext context) {
    final textColor = widget.isLight ? Colors.white : Colors.black;
    return ListTile(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      leading: CircleAvatar(
        radius: 24,
        backgroundColor: _profileLoaded ? widget.themeColor : Colors.grey[300],
        backgroundImage:
            _profileLoaded && _avatar.isNotEmpty ? NetworkImage(_avatar) : null,
        child:
            _profileLoaded && _avatar.isEmpty
                ? Text(
                  _name.isNotEmpty ? _name[0].toUpperCase() : '?',
                  style: TextStyle(
                    color: textColor,
                    fontWeight: FontWeight.bold,
                  ),
                )
                : null,
      ),
      title: Text(_name, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(
        widget.conv.lastMessage,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: Colors.grey[500]),
      ),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            widget.conv.lastMessageAt > 0
                ? widget.formatTime(widget.conv.lastMessageAt)
                : '',
            style: TextStyle(fontSize: 11, color: Colors.grey[400]),
          ),
          if (widget.conv.unreadCount > 0)
            Container(
              margin: const EdgeInsets.only(top: 4),
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: widget.themeColor,
                shape: BoxShape.circle,
              ),
              child: Text(
                '${widget.conv.unreadCount}',
                style: TextStyle(
                  fontSize: 10,
                  color: widget.isLight ? Colors.white : Colors.black,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
        ],
      ),
      onTap:
          () => Navigator.push(
            context,
            MaterialPageRoute(
              builder:
                  (_) => ConversationPage(
                    conversationId: widget.conv.id,
                    otherUid: widget.conv.otherUid,
                    otherName: _name,
                    otherAvatar: _avatar,
                  ),
            ),
          ),
    );
  }
}

// ─── Skeleton ────────────────────────────────────────────────────────────────

class _MessagesSkeleton extends StatefulWidget {
  final bool isLight;
  const _MessagesSkeleton({required this.isLight});
  @override
  State<_MessagesSkeleton> createState() => _MessagesSkeletonState();
}

class _MessagesSkeletonState extends State<_MessagesSkeleton>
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
        return ListView.builder(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          itemCount: 7,
          itemBuilder:
              (_, __) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(
                  children: [
                    _box(48, 48, c, r: 24),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              _box(120, 13, c),
                              const Spacer(),
                              _box(36, 11, c),
                            ],
                          ),
                          const SizedBox(height: 6),
                          _box(double.infinity, 11, c),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
        );
      },
    );
  }
}
