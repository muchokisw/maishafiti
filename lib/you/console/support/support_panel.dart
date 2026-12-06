import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'support_conversation.dart';

class SupportPanel extends StatefulWidget {
  final String role;

  const SupportPanel({super.key, required this.role});

  @override
  State<SupportPanel> createState() => _SupportPanelState();
}

class _SupportPanelState extends State<SupportPanel> {
  final _fs = FirebaseFirestore.instance;
  final String _uid = FirebaseAuth.instance.currentUser?.uid ?? '';
  bool _starting = false;

  String _formatTime(int ms) {
    final dt = DateTime.fromMillisecondsSinceEpoch(ms);
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'now';
    if (diff.inHours < 1) return '${diff.inMinutes}m';
    if (diff.inDays < 1) return '${diff.inHours}h';
    if (diff.inDays < 7) return '${diff.inDays}d';
    return '${(diff.inDays / 7).floor()}w';
  }

  Future<String?> _assignSupportAgent() async {
    final usersSnap =
        await FirebaseFirestore.instance
            .collection('users')
            .where('role', isEqualTo: 'support')
            .get();
    if (usersSnap.docs.isEmpty) return null;

    final agentsMap = Map<String, dynamic>.fromEntries(
      usersSnap.docs.map((d) => MapEntry(d.id, d.data())),
    );
    final eligibleAgents = <String, int>{};

    for (final entry in agentsMap.entries) {
      final agentUid = entry.key;
      final rrSnap = await _fs.collection('roundRobin').doc(agentUid).get();
      final rrData = rrSnap.data();
      if (rrData?['active'] == false) continue;
      final lastAssigned = (rrData?['lastAssignedAt'] as int?) ?? 0;
      eligibleAgents[agentUid] = lastAssigned;
    }

    if (eligibleAgents.isEmpty) return null;

    final sorted =
        eligibleAgents.entries.toList()
          ..sort((a, b) => a.value.compareTo(b.value));
    final selectedUid = sorted.first.key;

    await _fs.collection('roundRobin').doc(selectedUid).set({
      'lastAssignedAt': DateTime.now().millisecondsSinceEpoch,
    }, SetOptions(merge: true));

    return selectedUid;
  }

  Future<void> _startNewConversation() async {
    if (_starting) return;
    setState(() => _starting = true);
    try {
      final agentUid = await _assignSupportAgent();
      if (!mounted) return;
      if (agentUid == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'No support agents available right now. Please try again later.',
            ),
          ),
        );
        return;
      }

      final now = DateTime.now().millisecondsSinceEpoch;
      final convId = 'support_${_uid}_$now';

      // Do NOT write to Firestore yet — deferred until first message is sent.

      if (!mounted) return;

      final snap =
          await FirebaseFirestore.instance
              .collection('socialUsers')
              .doc(agentUid)
              .get();
      String agentName = 'Support';
      String agentAvatar = '';
      if (snap.exists) {
        final s = snap.data() ?? {};
        final dn = s['displayName']?.toString() ?? '';
        if (dn.isNotEmpty) agentName = dn;
        agentAvatar = s['avatarUrl']?.toString() ?? '';
      }

      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder:
              (_) => SupportConversationPage(
                conversationId: convId,
                otherUid: agentUid,
                otherName: agentName,
                otherAvatar: agentAvatar,
                showOtherAsSupport: true,
                isNew: true,
                createdAt: now,
              ),
        ),
      );
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  Stream<List<_SupportConv>> _getConvsStream() {
    if (widget.role == 'admin') {
      return _fs
          .collection('supportIndex')
          .orderBy('lastMessageAt', descending: true)
          .snapshots()
          .map((qs) {
            return qs.docs
                .map((doc) {
                  final m = doc.data();
                  return _SupportConv(
                    id: doc.id,
                    otherUid: m['userId']?.toString() ?? '',
                    lastMessage: m['lastMessage']?.toString() ?? '',
                    lastMessageAt: (m['lastMessageAt'] as int?) ?? 0,
                    unreadCount: 0,
                  );
                })
                .where((c) => c.otherUid.isNotEmpty && c.lastMessage.isNotEmpty)
                .toList();
          });
    }

    return FirebaseFirestore.instance
        .collection('supportConversations')
        .doc(_uid)
        .collection('chats')
        .orderBy('lastMessageAt', descending: true)
        .snapshots()
        .map((snap) {
          return snap.docs
              .map((doc) {
                final m = doc.data();
                return _SupportConv(
                  id: doc.id,
                  otherUid: m['otherUserId']?.toString() ?? '',
                  lastMessage: m['lastMessage']?.toString() ?? '',
                  lastMessageAt: (m['lastMessageAt'] as int?) ?? 0,
                  unreadCount: (m['unreadCount'] as int?) ?? 0,
                );
              })
              .where((c) => c.otherUid.isNotEmpty && c.lastMessage.isNotEmpty)
              .toList();
        });
  }

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final themeColor = isLight ? Colors.teal[900]! : Colors.teal[100]!;
    final isUser = widget.role != 'admin' && widget.role != 'support';

    return Stack(
      fit: StackFit.expand,
      children: [
        StreamBuilder<List<_SupportConv>>(
          stream: _getConvsStream(),
          builder: (context, snap) {
            if (snap.connectionState == ConnectionState.waiting) {
              return _SupportSkeleton(isLight: isLight, themeColor: themeColor);
            }
            final convs = snap.data ?? [];
            if (convs.isEmpty) {
              return Center(
                child: Text(
                  isUser
                      ? 'No support conversations yet.\nTap + to get help.'
                      : 'No conversations yet.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey[500]),
                ),
              );
            }
            return ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
              itemCount: convs.length,
              itemBuilder:
                  (_, i) => _SupportConvTile(
                    conv: convs[i],
                    uid: _uid,
                    themeColor: themeColor,
                    isLight: isLight,
                    formatTime: _formatTime,
                    isUserView: isUser,
                  ),
            );
          },
        ),
        if (isUser)
          Positioned(
            bottom: 24,
            right: 24,
            child: FloatingActionButton(
              heroTag: 'new_support',
              backgroundColor: themeColor,
              foregroundColor: isLight ? Colors.white : Colors.black,
              elevation: 0,
              onPressed: _starting ? null : _startNewConversation,
              child:
                  _starting
                      ? SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: isLight ? Colors.white : Colors.black,
                        ),
                      )
                      : const Icon(Icons.edit),
            ),
          ),
      ],
    );
  }
}

class _SupportConv {
  final String id;
  final String otherUid;
  final String lastMessage;
  final int lastMessageAt;
  final int unreadCount;

  const _SupportConv({
    required this.id,
    required this.otherUid,
    required this.lastMessage,
    required this.lastMessageAt,
    required this.unreadCount,
  });
}

class _SupportConvTile extends StatefulWidget {
  final _SupportConv conv;
  final String uid;
  final Color themeColor;
  final bool isLight;
  final String Function(int) formatTime;
  final bool isUserView;

  const _SupportConvTile({
    required this.conv,
    required this.uid,
    required this.themeColor,
    required this.isLight,
    required this.formatTime,
    this.isUserView = false,
  });

  @override
  State<_SupportConvTile> createState() => _SupportConvTileState();
}

class _SupportConvTileState extends State<_SupportConvTile> {
  String _name = '';
  String _avatar = '';
  bool _loading = true;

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
    }
    final sData = s.data();
    if (sData != null) {
      final sn = sData['displayName']?.toString() ?? '';
      if (sn.isNotEmpty) name = sn;
      avatar = sData['avatarUrl']?.toString() ?? '';
    }
    if (mounted)
      setState(() {
        _name = name;
        _avatar = avatar;
        _loading = false;
      });
  }

  @override
  Widget build(BuildContext context) {
    final textColor = widget.isLight ? Colors.white : Colors.black;
    final displayName = widget.isUserView ? 'MaishaFiti Support' : _name;
    final displayInitial =
        widget.isUserView
            ? 'M'
            : (_name.isNotEmpty ? _name[0].toUpperCase() : '?');
    return ListTile(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      leading:
          (_loading && !widget.isUserView)
              ? Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: Colors.grey.withOpacity(0.35),
                  shape: BoxShape.circle,
                ),
              )
              : CircleAvatar(
                radius: 24,
                backgroundColor: widget.themeColor,
                backgroundImage:
                    (!widget.isUserView && _avatar.isNotEmpty)
                        ? NetworkImage(_avatar)
                        : null,
                child: Text(
                  displayInitial,
                  style: TextStyle(
                    color: textColor,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
      title: Text(
        displayName,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        widget.conv.lastMessage.isEmpty
            ? 'New conversation'
            : widget.conv.lastMessage,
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
                  (_) => SupportConversationPage(
                    conversationId: widget.conv.id,
                    otherUid: widget.conv.otherUid,
                    otherName: _name,
                    otherAvatar: _avatar,
                    showOtherAsSupport: widget.isUserView,
                  ),
            ),
          ),
    );
  }
}

/// Navigates the current user into a new (or first) support conversation
/// by running the round-robin agent assignment automatically.
class NewSupportConversationPage extends StatefulWidget {
  const NewSupportConversationPage({super.key});

  @override
  State<NewSupportConversationPage> createState() =>
      _NewSupportConversationPageState();
}

class _NewSupportConversationPageState
    extends State<NewSupportConversationPage> {
  final _fs = FirebaseFirestore.instance;
  final String _uid = FirebaseAuth.instance.currentUser?.uid ?? '';
  String? _error;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<String?> _assignAgent() async {
    final usersSnap =
        await FirebaseFirestore.instance
            .collection('users')
            .where('role', isEqualTo: 'support')
            .get();
    if (usersSnap.docs.isEmpty) return null;
    final agentsMap = Map<String, dynamic>.fromEntries(
      usersSnap.docs.map((d) => MapEntry(d.id, d.data())),
    );
    final eligible = <String, int>{};
    for (final entry in agentsMap.entries) {
      final rrSnap = await _fs.collection('roundRobin').doc(entry.key).get();
      final rrData = rrSnap.data();
      if (rrData?['active'] == false) continue;
      eligible[entry.key] = (rrData?['lastAssignedAt'] as int?) ?? 0;
    }
    if (eligible.isEmpty) return null;
    final sorted =
        eligible.entries.toList()..sort((a, b) => a.value.compareTo(b.value));
    final selected = sorted.first.key;
    await _fs.collection('roundRobin').doc(selected).set({
      'lastAssignedAt': DateTime.now().millisecondsSinceEpoch,
    }, SetOptions(merge: true));
    return selected;
  }

  Future<void> _start() async {
    try {
      final agentUid = await _assignAgent();
      if (!mounted) return;
      if (agentUid == null) {
        setState(
          () =>
              _error =
                  'No support agents are available right now.\nPlease try again later.',
        );
        return;
      }
      final now = DateTime.now().millisecondsSinceEpoch;
      final convId = 'support_${_uid}_$now';
      final ts = now;
      await Future.wait([
        FirebaseFirestore.instance
            .collection('supportConversations')
            .doc(_uid)
            .collection('chats')
            .doc(convId)
            .set({
              'otherUserId': agentUid,
              'lastMessage': '',
              'lastMessageAt': ts,
              'unreadCount': 0,
            }),
        FirebaseFirestore.instance
            .collection('supportConversations')
            .doc(agentUid)
            .collection('chats')
            .doc(convId)
            .set({
              'otherUserId': _uid,
              'lastMessage': '',
              'lastMessageAt': ts,
              'unreadCount': 0,
            }),
        _fs.collection('supportIndex').doc(convId).set({
          'userId': _uid,
          'agentId': agentUid,
          'lastMessage': '',
          'lastMessageAt': ts,
          'status': 'open',
          'createdAt': ts,
        }),
      ]);
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder:
              (_) => SupportConversationPage(
                conversationId: convId,
                otherUid: agentUid,
                otherName: 'Support',
                otherAvatar: '',
                showOtherAsSupport: true,
              ),
        ),
      );
    } catch (_) {
      if (mounted)
        setState(() => _error = 'Something went wrong. Please try again.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final themeColor = isLight ? Colors.teal[900]! : Colors.teal[100]!;
    return Scaffold(
      appBar: AppBar(
        elevation: 0,
        toolbarHeight: 72,
        backgroundColor: Colors.transparent,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios, color: themeColor),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: Center(
        child:
            _error != null
                ? Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.error_outline, color: Colors.red[400], size: 48),
                    const SizedBox(height: 16),
                    Text(
                      _error!,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.grey[600]),
                    ),
                    const SizedBox(height: 16),
                    TextButton(
                      onPressed: () {
                        setState(() => _error = null);
                        _start();
                      },
                      child: const Text('Try again'),
                    ),
                  ],
                )
                : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(color: themeColor),
                    const SizedBox(height: 16),
                    Text(
                      'Connecting you to support...',
                      style: TextStyle(color: Colors.grey[600]),
                    ),
                  ],
                ),
      ),
    );
  }
}

class _SupportSkeleton extends StatefulWidget {
  final Color themeColor;
  final bool isLight;
  const _SupportSkeleton({required this.themeColor, required this.isLight});

  @override
  State<_SupportSkeleton> createState() => _SupportSkeletonState();
}

class _SupportSkeletonState extends State<_SupportSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      lowerBound: 0.3,
      upperBound: 0.7,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Widget _box(double w, double h, Color c, {double radius = 8}) => Container(
    width: w,
    height: h,
    decoration: BoxDecoration(
      color: c,
      borderRadius: BorderRadius.circular(radius),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final c = widget.isLight ? Colors.grey[300]! : Colors.grey[700]!;
    return AnimatedBuilder(
      animation: _ctrl,
      builder:
          (_, __) => Opacity(
            opacity: _ctrl.value,
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
              itemCount: 7,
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
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _box(120, 14, c),
                              const SizedBox(height: 6),
                              _box(200, 12, c),
                            ],
                          ),
                        ),
                        _box(30, 11, c, radius: 4),
                      ],
                    ),
                  ),
            ),
          ),
    );
  }
}
