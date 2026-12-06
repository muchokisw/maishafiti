import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../../../services/theme_notifier.dart';

class SupportConversationPage extends StatefulWidget {
  final String conversationId;
  final String otherUid;
  final String otherName;
  final String otherAvatar;
  final bool showOtherAsSupport;

  /// When true, the conversation documents have NOT been created in Firestore
  /// yet. They will be created on the first message send.
  final bool isNew;
  final int createdAt;

  const SupportConversationPage({
    super.key,
    required this.conversationId,
    required this.otherUid,
    required this.otherName,
    required this.otherAvatar,
    this.showOtherAsSupport = false,
    this.isNew = false,
    this.createdAt = 0,
  });

  @override
  State<SupportConversationPage> createState() =>
      _SupportConversationPageState();
}

class _SupportConversationPageState extends State<SupportConversationPage> {
  final String _uid = FirebaseAuth.instance.currentUser?.uid ?? '';
  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  bool _sending = false;
  String _myAvatar = '';
  String _myName = '';
  bool _profileLoaded = false;
  late bool _conversationSaved;

  @override
  void initState() {
    super.initState();
    _conversationSaved = !widget.isNew;
    if (_conversationSaved) _markAllRead();
    _loadMyProfile();
  }

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _markAllRead() async {
    await FirebaseFirestore.instance
        .collection('supportConversations')
        .doc(_uid)
        .collection('chats')
        .doc(widget.conversationId)
        .set({'unreadCount': 0}, SetOptions(merge: true));
    final batch = FirebaseFirestore.instance.batch();
    final snap =
        await FirebaseFirestore.instance
            .collection('supportMessages')
            .doc(widget.conversationId)
            .collection('entries')
            .where('read', isEqualTo: false)
            .get();
    for (final doc in snap.docs) {
      if (doc.data()['senderUserId'] != _uid) {
        batch.update(doc.reference, {'read': true});
      }
    }
    await batch.commit();
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    _controller.clear();
    try {
      final now = DateTime.now().millisecondsSinceEpoch;

      // If this is a new conversation, create the Firestore docs first.
      if (!_conversationSaved) {
        final ts = widget.createdAt > 0 ? widget.createdAt : now;
        await Future.wait([
          FirebaseFirestore.instance
              .collection('supportConversations')
              .doc(_uid)
              .collection('chats')
              .doc(widget.conversationId)
              .set({
                'otherUserId': widget.otherUid,
                'lastMessage': '',
                'lastMessageAt': ts,
                'unreadCount': 0,
              }),
          FirebaseFirestore.instance
              .collection('supportConversations')
              .doc(widget.otherUid)
              .collection('chats')
              .doc(widget.conversationId)
              .set({
                'otherUserId': _uid,
                'lastMessage': '',
                'lastMessageAt': ts,
                'unreadCount': 0,
              }),
          FirebaseFirestore.instance
              .collection('supportIndex')
              .doc(widget.conversationId)
              .set({
                'userId': _uid,
                'agentId': widget.otherUid,
                'lastMessage': '',
                'lastMessageAt': ts,
                'status': 'open',
                'createdAt': ts,
              }),
        ]);
        _conversationSaved = true;
      }

      await FirebaseFirestore.instance
          .collection('supportMessages')
          .doc(widget.conversationId)
          .collection('entries')
          .add({
            'senderUserId': _uid,
            'text': text,
            'createdAt': now,
            'read': false,
          });

      final convData = {'lastMessage': text, 'lastMessageAt': now};

      await Future.wait([
        FirebaseFirestore.instance
            .collection('supportConversations')
            .doc(_uid)
            .collection('chats')
            .doc(widget.conversationId)
            .set({
              ...convData,
              'otherUserId': widget.otherUid,
              'unreadCount': 0,
            }, SetOptions(merge: true)),
        FirebaseFirestore.instance
            .collection('supportConversations')
            .doc(widget.otherUid)
            .collection('chats')
            .doc(widget.conversationId)
            .set({
              ...convData,
              'otherUserId': _uid,
              'unreadCount': FieldValue.increment(1),
            }, SetOptions(merge: true)),
        FirebaseFirestore.instance
            .collection('supportIndex')
            .doc(widget.conversationId)
            .set(convData, SetOptions(merge: true)),
      ]);

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scrollController.hasClients) {
          _scrollController.animateTo(
            _scrollController.position.maxScrollExtent,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOut,
          );
        }
      });
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _loadMyProfile() async {
    final u =
        await FirebaseFirestore.instance.collection('users').doc(_uid).get();
    final s =
        await FirebaseFirestore.instance
            .collection('socialUsers')
            .doc(_uid)
            .get();
    String name = '';
    String avatar = '';
    if (u.exists) {
      final d = u.data()!;
      name = d['displayName']?.toString() ?? '';
      avatar = d['photoUrl']?.toString() ?? '';
    }
    if (s.exists) {
      final d = s.data()!;
      final sn = d['displayName']?.toString() ?? '';
      if (sn.isNotEmpty) name = sn;
      if (avatar.isEmpty) avatar = d['avatarUrl']?.toString() ?? '';
    }
    if (mounted)
      setState(() {
        _myAvatar = avatar;
        _myName = name;
        _profileLoaded = true;
      });
  }

  String _formatMessageTime(int ms) {
    if (ms <= 0) return '';
    final dt = DateTime.fromMillisecondsSinceEpoch(ms);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final msgDay = DateTime(dt.year, dt.month, dt.day);
    final diffDays = today.difference(msgDay).inDays;
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    final timeStr = '$hh:$mm';
    if (diffDays == 0) return timeStr;
    if (diffDays == 1) return 'Yesterday $timeStr';
    if (diffDays < 7) {
      const days = [
        'Monday',
        'Tuesday',
        'Wednesday',
        'Thursday',
        'Friday',
        'Saturday',
        'Sunday',
      ];
      return '${days[dt.weekday - 1]} $timeStr';
    }
    final day = dt.day;
    final suffix = _daySuffix(day);
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    final monthName = months[dt.month - 1];
    if (diffDays >= 31 || dt.year != now.year) {
      return '${day}$suffix $monthName ${dt.year} $timeStr';
    }
    return '${day}$suffix $monthName $timeStr';
  }

  String _daySuffix(int day) {
    if (day >= 11 && day <= 13) return 'th';
    switch (day % 10) {
      case 1:
        return 'st';
      case 2:
        return 'nd';
      case 3:
        return 'rd';
      default:
        return 'th';
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final themeColor = isLight ? Colors.teal[900]! : Colors.teal[100]!;
    final textOnTheme = isLight ? Colors.white : Colors.black;

    return Scaffold(
      appBar: AppBar(
        elevation: 0,
        toolbarHeight: 72,
        backgroundColor: Colors.transparent,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios, color: themeColor),
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          ValueListenableBuilder<ThemeMode>(
            valueListenable: ThemeNotifier.themeMode,
            builder: (context, mode, _) {
              final light =
                  mode == ThemeMode.light ||
                  (mode == ThemeMode.system &&
                      MediaQuery.of(context).platformBrightness ==
                          Brightness.light);
              return IconButton(
                icon: Icon(
                  light ? Icons.brightness_4 : Icons.brightness_6,
                  color: themeColor,
                ),
                onPressed: ThemeNotifier.toggleTheme,
              );
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Column(
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor: themeColor,
                  backgroundImage:
                      (!widget.showOtherAsSupport &&
                              widget.otherAvatar.isNotEmpty)
                          ? NetworkImage(widget.otherAvatar)
                          : null,
                  child: Text(
                    widget.showOtherAsSupport
                        ? 'M'
                        : (widget.otherName.isNotEmpty
                            ? widget.otherName[0].toUpperCase()
                            : '?'),
                    style: TextStyle(
                      color: textOnTheme,
                      fontWeight: FontWeight.bold,
                      fontSize: 22,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  widget.showOtherAsSupport
                      ? 'MaishaFiti Support'
                      : (widget.otherName.isNotEmpty
                          ? widget.otherName
                          : 'MaishaFiti Support'),
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: themeColor,
                    fontSize: 16,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream:
                  FirebaseFirestore.instance
                      .collection('supportMessages')
                      .doc(widget.conversationId)
                      .collection('entries')
                      .orderBy('createdAt')
                      .snapshots(),
              builder: (context, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                final docs = snap.data?.docs ?? [];
                if (docs.isEmpty) {
                  return Center(
                    child: Text(
                      'Start the conversation!',
                      style: TextStyle(color: Colors.grey[400]),
                    ),
                  );
                }
                final msgs =
                    docs.map((d) => {...d.data(), '_id': d.id}).toList();

                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (_scrollController.hasClients) {
                    _scrollController.jumpTo(
                      _scrollController.position.maxScrollExtent,
                    );
                  }
                });

                return ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  itemCount: msgs.length,
                  itemBuilder: (_, i) {
                    final msg = msgs[i];
                    final isMine = msg['senderUserId'] == _uid;
                    final text = msg['text']?.toString() ?? '';
                    final ts = (msg['createdAt'] as int?) ?? 0;

                    return Align(
                      alignment:
                          isMine ? Alignment.centerRight : Alignment.centerLeft,
                      child: Column(
                        crossAxisAlignment:
                            isMine
                                ? CrossAxisAlignment.end
                                : CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            margin: const EdgeInsets.only(top: 4),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            constraints: BoxConstraints(
                              maxWidth:
                                  MediaQuery.of(context).size.width * 0.72,
                            ),
                            decoration: BoxDecoration(
                              color:
                                  isMine
                                      ? themeColor
                                      : (isLight
                                          ? Colors.grey[200]
                                          : Colors.grey[800]),
                              borderRadius: BorderRadius.circular(24),
                            ),
                            child: Text(
                              text,
                              style: TextStyle(
                                color:
                                    isMine
                                        ? textOnTheme
                                        : (isLight
                                            ? Colors.black87
                                            : Colors.white70),
                                fontSize: 14,
                              ),
                            ),
                          ),
                          if (ts > 0)
                            Padding(
                              padding: const EdgeInsets.only(top: 2, bottom: 4),
                              child: Text(
                                _formatMessageTime(ts),
                                style: TextStyle(
                                  fontSize: 10,
                                  color: Colors.grey[500],
                                ),
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
          SafeArea(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: Theme.of(context).scaffoldBackgroundColor,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  CircleAvatar(
                    radius: 22,
                    backgroundColor:
                        _profileLoaded ? themeColor : Colors.grey[300],
                    backgroundImage:
                        _profileLoaded && _myAvatar.isNotEmpty
                            ? NetworkImage(_myAvatar)
                            : null,
                    child:
                        _profileLoaded && _myAvatar.isEmpty
                            ? Text(
                              _myName.isNotEmpty
                                  ? _myName[0].toUpperCase()
                                  : '?',
                              style: TextStyle(
                                color: textOnTheme,
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            )
                            : null,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      textCapitalization: TextCapitalization.sentences,
                      maxLines: 1,
                      decoration: InputDecoration(
                        hintText: 'Message',
                        hintStyle: TextStyle(color: Colors.grey[600]),
                        filled: true,
                        fillColor:
                            isLight ? Colors.grey[100] : Colors.grey[900],
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 32,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(48),
                          borderSide: BorderSide.none,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(48),
                          borderSide: BorderSide.none,
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(48),
                          borderSide: BorderSide(
                            color: themeColor.withOpacity(0.3),
                            width: 1.5,
                          ),
                        ),
                      ),
                      onSubmitted: (_) => _send(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _sending
                      ? SizedBox(
                        width: 44,
                        height: 44,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: themeColor,
                        ),
                      )
                      : SizedBox(
                        width: 44,
                        height: 44,
                        child: FilledButton(
                          onPressed: _send,
                          style: FilledButton.styleFrom(
                            backgroundColor: themeColor,
                            foregroundColor: textOnTheme,
                            shape: const CircleBorder(),
                            padding: EdgeInsets.zero,
                          ),
                          child: const Icon(Icons.send_rounded, size: 20),
                        ),
                      ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
