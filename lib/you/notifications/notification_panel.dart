import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../social/profile/user_profile.dart';
import '../social/challenges/challenge_details.dart';
import '../social/feed/post.dart';
import 'conversation.dart';

class NotificationPanel extends StatefulWidget {
  const NotificationPanel({super.key});

  @override
  State<NotificationPanel> createState() => _NotificationPanelState();
}

class _NotificationPanelState extends State<NotificationPanel> {
  final _fs = FirebaseFirestore.instance;
  final String _uid = FirebaseAuth.instance.currentUser?.uid ?? '';

  String _formatTime(int ms) {
    final dt = DateTime.fromMillisecondsSinceEpoch(ms);
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'just now';
    if (diff.inHours < 1) return '${diff.inMinutes}m ago';
    if (diff.inDays < 1) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return '${(diff.inDays / 7).floor()}w ago';
  }

  Future<void> _markRead(String id) async {
    await _fs
        .collection('notifications')
        .doc(_uid)
        .collection('items')
        .doc(id)
        .update({'read': true});
  }

  IconData _iconFor(String type) {
    switch (type) {
      case 'like':
        return Icons.favorite;
      case 'comment':
        return Icons.chat_bubble;
      case 'friend_request':
        return Icons.person_add;
      case 'friend_accept':
        return Icons.people;
      case 'challenge':
        return Icons.emoji_events;
      case 'message':
        return Icons.chat_bubble_outline;
      default:
        return Icons.notifications;
    }
  }

  void _navigate(BuildContext context, Map<String, dynamic> notif) {
    final type = notif['type']?.toString() ?? '';
    final payload =
        notif['payload'] is Map
            ? Map<String, dynamic>.from(notif['payload'] as Map)
            : <String, dynamic>{};
    final fromUid = notif['fromUserId']?.toString() ?? '';

    switch (type) {
      case 'like':
      case 'comment':
        final postId = payload['postId']?.toString() ?? '';
        final authorId = payload['authorId']?.toString() ?? '';
        if (postId.isNotEmpty && authorId.isNotEmpty) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder:
                  (_) => PostDetailsPage(postId: postId, authorId: authorId),
            ),
          );
        }
        break;
      case 'friend_request':
      case 'friend_accept':
        if (fromUid.isNotEmpty) {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => UserProfilePage(userId: fromUid)),
          );
        }
        break;
      case 'challenge':
        final challengeId = payload['challengeId']?.toString() ?? '';
        if (challengeId.isNotEmpty) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => ChallengeDetailsPage(challengeId: challengeId),
            ),
          );
        }
        break;
      case 'message':
        final convId = payload['conversationId']?.toString() ?? '';
        final otherName = payload['senderName']?.toString() ?? '';
        final otherAvatar = payload['senderAvatar']?.toString() ?? '';
        if (convId.isNotEmpty && fromUid.isNotEmpty) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder:
                  (_) => ConversationPage(
                    conversationId: convId,
                    otherUid: fromUid,
                    otherName: otherName,
                    otherAvatar: otherAvatar,
                  ),
            ),
          );
        }
        break;
    }
  }

  String _defaultTitleFor(String type) {
    switch (type) {
      case 'like': return 'Someone liked your post';
      case 'comment': return 'New comment on your post';
      case 'friend_request': return 'Friend request';
      case 'friend_accept': return 'Friend request accepted';
      case 'challenge': return 'Challenge update';
      default: return 'Notification';
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final themeColor = isLight ? Colors.teal[900]! : Colors.teal[100]!;

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream:
          _fs
              .collection('notifications')
              .doc(_uid)
              .collection('items')
              .orderBy('createdAt', descending: true)
              .snapshots(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return _NotificationSkeleton(isLight: isLight);
        }
        if (!snap.hasData || snap.data!.docs.isEmpty) {
          return Center(
            child: Text(
              'No notifications yet.',
              style: TextStyle(color: Colors.grey[500]),
            ),
          );
        }

        final notifs =
            snap.data!.docs
                .map((d) {
                  final m = Map<String, dynamic>.from(d.data());
                  m['_id'] = d.id;
                  return m;
                })
                .where((n) => n['type']?.toString() != 'message')
                .toList();

        if (notifs.isEmpty) {
          return Center(
            child: Text(
              'No notifications yet.',
              style: TextStyle(color: Colors.grey[500]),
            ),
          );
        }

        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
          itemCount: notifs.length,
          separatorBuilder: (_, __) => const SizedBox(height: 0),
          itemBuilder: (_, i) {
            final n = notifs[i];
            final id = n['_id']?.toString() ?? '';
            final read = n['read'] == true;
            final type = n['type']?.toString() ?? '';
            final title = (n['title']?.toString() ?? '').isNotEmpty
                ? n['title']!.toString()
                : _defaultTitleFor(type);
            final body = n['body']?.toString() ?? '';
            final createdAt = (n['createdAt'] as int?) ?? 0;
            final textColor = isLight ? Colors.white : Colors.black;

            return ListTile(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              tileColor:
                  read ? Colors.transparent : themeColor.withOpacity(0.07),
              onTap: () {
                if (!read) _markRead(id);
                _navigate(context, n);
              },
              leading: CircleAvatar(
                radius: 24,
                backgroundColor: themeColor,
                child: Icon(_iconFor(type), color: textColor, size: 20),
              ),
              title: Text(
                title,
                style: TextStyle(
                  fontWeight: read ? FontWeight.normal : FontWeight.w600,
                  fontSize: 14,
                ),
              ),
              subtitle:
                  body.isNotEmpty
                      ? Text(
                        body,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13, color: Colors.grey[500]),
                      )
                      : null,
              trailing: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    createdAt > 0 ? _formatTime(createdAt) : '',
                    style: TextStyle(fontSize: 11, color: Colors.grey[400]),
                  ),
                  if (!read)
                    Container(
                      margin: const EdgeInsets.only(top: 4),
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: themeColor,
                        shape: BoxShape.circle,
                      ),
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

// ─── Skeleton ────────────────────────────────────────────────────────────────

class _NotificationSkeleton extends StatefulWidget {
  final bool isLight;
  const _NotificationSkeleton({required this.isLight});
  @override
  State<_NotificationSkeleton> createState() => _NotificationSkeletonState();
}

class _NotificationSkeletonState extends State<_NotificationSkeleton>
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
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
          itemCount: 8,
          itemBuilder:
              (_, __) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    _box(40, 40, c, r: 20),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _box(160, 13, c),
                          const SizedBox(height: 6),
                          _box(110, 11, c),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    _box(38, 11, c),
                  ],
                ),
              ),
        );
      },
    );
  }
}
