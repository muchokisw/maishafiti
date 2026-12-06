import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../../../services/theme_notifier.dart';
import '../profile/user_profile.dart';

class PostDetailsPage extends StatefulWidget {
  final String postId;
  final String authorId;

  const PostDetailsPage({
    super.key,
    required this.postId,
    required this.authorId,
  });

  @override
  State<PostDetailsPage> createState() => _PostDetailsPageState();
}

class _PostDetailsPageState extends State<PostDetailsPage> {
  final _commentCtrl = TextEditingController();
  final _commentFocusNode = FocusNode();
  final _scrollCtrl = ScrollController();
  bool _isSubmittingComment = false;
  late Future<Map<String, dynamic>> _postFuture;

  String get _uid => FirebaseAuth.instance.currentUser?.uid ?? '';

  @override
  void initState() {
    super.initState();
    _postFuture = _fetchPost();
  }

  @override
  void dispose() {
    _commentCtrl.dispose();
    _commentFocusNode.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<Map<String, dynamic>> _fetchPost() async {
    final postSnap =
        await FirebaseFirestore.instance
            .collection('socialPosts')
            .doc(widget.postId)
            .get();
    if (!postSnap.exists) return {};
    return postSnap.data() ?? {};
  }

  Future<void> _submitComment() async {
    final text = _commentCtrl.text.trim();
    if (text.isEmpty || _isSubmittingComment || _uid.isEmpty) return;
    setState(() => _isSubmittingComment = true);
    try {
      await FirebaseFirestore.instance
          .collection('comments')
          .doc(widget.postId)
          .collection('entries')
          .add({
            'authorId': _uid,
            'content': text,
            'createdAt': DateTime.now().millisecondsSinceEpoch,
          });
      await FirebaseFirestore.instance
          .collection('socialPosts')
          .doc(widget.postId)
          .update({'commentCount': FieldValue.increment(1)});

      _commentCtrl.clear();
      if (widget.authorId.isNotEmpty && widget.authorId != _uid) {
        try {
          await FirebaseFirestore.instance
              .collection('notifications')
              .doc(widget.authorId)
              .collection('items')
              .add({
                'type': 'comment',
                'title':
                    '${FirebaseAuth.instance.currentUser?.displayName ?? 'Someone'} commented on your post',
                'body': text,
                'fromUserId': _uid,
                'read': false,
                'createdAt': DateTime.now().millisecondsSinceEpoch,
                'payload': {
                  'postId': widget.postId,
                  'authorId': widget.authorId,
                },
              });
        } catch (_) {}
      }
      // Scroll to bottom after a short delay for the new item to render
      await Future.delayed(const Duration(milliseconds: 300));
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmittingComment = false);
    }
  }

  // ── Helpers ──────────────────────────────────────────────────────────────

  String _formatRelativeTime(int ms) {
    final dt = DateTime.fromMillisecondsSinceEpoch(ms);
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.inSeconds < 60) return '${diff.inSeconds}s';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m';
    if (diff.inHours < 24) return '${diff.inHours}h';
    if (diff.inDays < 7) return '${diff.inDays}d';
    if (diff.inDays < 30) return '${(diff.inDays / 7).floor()}w';
    if (diff.inDays < 365) return '${(diff.inDays / 30).floor()}mo';
    return '${(diff.inDays / 365).floor()}y';
  }

  // ── Widgets ──────────────────────────────────────────────────────────────

  Widget _buildAvatar({
    required BuildContext context,
    required String? photoUrl,
    double radius = 20,
    String? displayName,
  }) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final themeColor = isLight ? Colors.teal[900]! : Colors.teal[100]!;
    final textColor = isLight ? Colors.white : Colors.black;
    final initial =
        (displayName != null && displayName.isNotEmpty)
            ? displayName[0].toUpperCase()
            : 'U';
    final size = radius * 2;

    Widget fallback = Text(
      initial,
      style: TextStyle(
        fontSize: radius * 0.8,
        fontWeight: FontWeight.bold,
        color: textColor,
      ),
    );

    return CircleAvatar(
      radius: radius,
      backgroundColor: themeColor,
      child: ClipOval(
        child:
            photoUrl != null && photoUrl.isNotEmpty
                ? Image.network(
                  photoUrl,
                  width: size,
                  height: size,
                  fit: BoxFit.cover,
                  loadingBuilder: (context, child, loadingProgress) {
                    if (loadingProgress == null) return child;
                    return _Skeleton(
                      width: size,
                      height: size,
                      borderRadius: radius,
                    );
                  },
                  errorBuilder: (_, __, ___) => fallback,
                )
                : fallback,
      ),
    );
  }

  Widget _buildUserHeader({
    required BuildContext context,
    required String userId,
    required int timestamp,
    required String text,
    bool isBoldName = true,
  }) {
    return FutureBuilder<List<DocumentSnapshot>>(
      future: Future.wait([
        FirebaseFirestore.instance.collection('users').doc(userId).get(),
        FirebaseFirestore.instance.collection('socialUsers').doc(userId).get(),
      ]),
      builder: (context, snaps) {
        if (!snaps.hasData) {
          return const SizedBox(height: 60);
        }
        final user =
            snaps.data![0].exists
                ? snaps.data![0].data() as Map<String, dynamic>? ?? {}
                : {};
        final social =
            snaps.data![1].exists
                ? snaps.data![1].data() as Map<String, dynamic>? ?? {}
                : {};

        final name =
            user['displayName']?.toString() ?? social['username'] ?? 'User';
        final username =
            social['username']?.toString() ??
            name.toLowerCase().replaceAll(' ', '');
        final photo =
            social['avatarUrl']?.toString() ??
            user['profilePicUrl']?.toString();

        return GestureDetector(
          onTap:
              () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => UserProfilePage(userId: userId),
                ),
              ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildAvatar(
                context: context,
                photoUrl: photo,
                displayName: name,
                radius: 18,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: TextStyle(
                        fontWeight:
                            isBoldName ? FontWeight.bold : FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    Text(
                      username,
                      style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                    ),
                    const SizedBox(height: 6),
                    if (text.isNotEmpty) ...[
                      Text(
                        text,
                        style: const TextStyle(fontSize: 14, height: 1.3),
                      ),
                      const SizedBox(height: 4),
                    ],
                    Text(
                      _formatRelativeTime(timestamp),
                      style: TextStyle(fontSize: 11, color: Colors.grey[500]),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // ── Build ────────────────────────────────────────────────────────────────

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
      ),
      body: FutureBuilder<Map<String, dynamic>>(
        future: _postFuture,
        builder: (context, postSnap) {
          if (postSnap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final post = postSnap.data ?? {};
          if (post.isEmpty) {
            return const Center(child: Text('Post not found.'));
          }

          final text =
              post['content']?.toString() ?? post['text']?.toString() ?? '';
          final createdAt = (post['createdAt'] as int?) ?? 0;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Text(
                    'Comments',
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: themeColor,
                    ),
                  ),
                ),
              ),
              Expanded(
                child: ListView(
                  controller: _scrollCtrl,
                  padding: const EdgeInsets.all(16),
                  children: [
                    // ── Post Owner Section ──────────────────────────────
                    _buildUserHeader(
                      context: context,
                      userId: widget.authorId,
                      timestamp: createdAt,
                      text: text,
                    ),
                    const SizedBox(height: 16),
                    Divider(color: Colors.grey[300], thickness: 0.5),
                    const SizedBox(height: 16),
                    // ── Comments Thread ─────────────────────────────────
                    StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                      stream:
                          FirebaseFirestore.instance
                              .collection('comments')
                              .doc(widget.postId)
                              .collection('entries')
                              .orderBy('createdAt')
                              .snapshots(),
                      builder: (context, snap) {
                        if (snap.connectionState == ConnectionState.waiting) {
                          return const Center(
                            child: CircularProgressIndicator(),
                          );
                        }
                        final docs = snap.data?.docs ?? [];
                        if (docs.isEmpty) {
                          return const SizedBox.shrink();
                        }

                        return ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: docs.length,
                          separatorBuilder:
                              (_, __) => const SizedBox(height: 20),
                          itemBuilder: (context, index) {
                            final c = docs[index].data();
                            return _buildUserHeader(
                              context: context,
                              userId:
                                  c['userId']?.toString() ??
                                  c['authorId']?.toString() ??
                                  '',
                              timestamp: (c['createdAt'] as int?) ?? 0,
                              text:
                                  c['text']?.toString() ??
                                  c['content']?.toString() ??
                                  '',
                              isBoldName: false,
                            );
                          },
                        );
                      },
                    ),
                  ],
                ),
              ),
              // ── Comment input ─────────────────────────────────────────────
              SafeArea(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: Theme.of(context).scaffoldBackgroundColor,
                  ),
                  child: FutureBuilder<List<DocumentSnapshot>>(
                    future: Future.wait([
                      FirebaseFirestore.instance
                          .collection('users')
                          .doc(_uid)
                          .get(),
                      FirebaseFirestore.instance
                          .collection('socialUsers')
                          .doc(_uid)
                          .get(),
                    ]),
                    builder: (context, snaps) {
                      final user =
                          snaps.hasData && snaps.data![0].exists
                              ? snaps.data![0].data()
                                      as Map<String, dynamic>? ??
                                  {}
                              : {};
                      final social =
                          snaps.hasData && snaps.data![1].exists
                              ? snaps.data![1].data()
                                      as Map<String, dynamic>? ??
                                  {}
                              : {};
                      final myName =
                          user['displayName']?.toString() ??
                          social['username'] ??
                          'Me';
                      final myPhoto =
                          social['avatarUrl']?.toString() ??
                          user['profilePicUrl']?.toString();

                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          _buildAvatar(
                            context: context,
                            photoUrl: myPhoto,
                            displayName: myName,
                            radius: 22,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: _commentCtrl,
                              focusNode: _commentFocusNode,
                              textCapitalization: TextCapitalization.sentences,
                              maxLines: 1,
                              decoration: InputDecoration(
                                hintText: 'Comment',
                                hintStyle: TextStyle(
                                  color: Colors.grey[600],
                                  fontSize: 15,
                                ),
                                filled: true,
                                fillColor:
                                    isLight
                                        ? Colors.grey[100]
                                        : Colors.grey[900],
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
                              onSubmitted: (_) => _submitComment(),
                            ),
                          ),
                          const SizedBox(width: 8),
                          _isSubmittingComment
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
                                  onPressed: _submitComment,
                                  style: FilledButton.styleFrom(
                                    backgroundColor: themeColor,
                                    foregroundColor:
                                        isLight ? Colors.white : Colors.black,
                                    shape: const CircleBorder(),
                                    padding: EdgeInsets.zero,
                                  ),
                                  child: const Icon(
                                    Icons.send_rounded,
                                    size: 20,
                                  ),
                                ),
                              ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Skeleton extends StatefulWidget {
  final double width;
  final double height;
  final double borderRadius;

  const _Skeleton({
    required this.width,
    required this.height,
    this.borderRadius = 8,
  });

  @override
  State<_Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<_Skeleton>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    )..repeat(reverse: true);
    _animation = Tween<double>(begin: 0.4, end: 0.8).animate(_controller);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    return FadeTransition(
      opacity: _animation,
      child: Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          color: isLight ? Colors.grey[300] : Colors.grey[800],
          borderRadius: BorderRadius.circular(widget.borderRadius),
        ),
      ),
    );
  }
}

// ── End of file
