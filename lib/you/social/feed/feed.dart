import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../profile/user_profile.dart';
import 'post.dart';

class FeedPage extends StatefulWidget {
  final VoidCallback? onAddFriends;
  final VoidCallback? onJoinGroup;

  const FeedPage({super.key, this.onAddFriends, this.onJoinGroup});

  @override
  State<FeedPage> createState() => _FeedPageState();
}

class _FeedPageState extends State<FeedPage> {
  final _fs = FirebaseFirestore.instance;
  late Future<List<_SocialPost>> _postsFuture;

  String get _uid => FirebaseAuth.instance.currentUser?.uid ?? '';

  @override
  void initState() {
    super.initState();
    _postsFuture = _fetchCombinedFeed();
  }

  // ── Data ────────────────────────────────────────────────────────────────
  Future<List<_SocialPost>> _fetchCombinedFeed() async {
    final results = await Future.wait([
      _fetchFriendsFeed(),
      _fetchGroupsFeed(),
    ]);
    final combined = [...results[0], ...results[1]];
    final seen = <String>{};
    final deduped =
        combined.where((p) => seen.add('${p.authorId}:${p.id}')).toList();
    deduped.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return deduped;
  }

  Future<List<_SocialPost>> _fetchFriendsFeed() async {
    // Get friend UIDs
    final friendsSnap =
        await _fs.collection('friends').doc(_uid).collection('list').get();
    final friendUids = <String>[_uid]; // include own posts
    friendUids.addAll(friendsSnap.docs.map((d) => d.id));

    final posts = <_SocialPost>[];
    for (final uid in friendUids) {
      final snap =
          await FirebaseFirestore.instance
              .collection('socialPosts')
              .where('authorId', isEqualTo: uid)
              .get();
      for (final doc in snap.docs) {
        posts.add(_SocialPost.fromMap(doc.id, doc.data()));
      }
    }
    posts.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return posts;
  }

  Future<List<_SocialPost>> _fetchGroupsFeed() async {
    // Get groups I belong to
    final snap =
        await _fs
            .collection('groupMembers')
            .where('userId', isEqualTo: _uid)
            .get();
    if (snap.docs.isEmpty) return [];
    final myGroupIds =
        snap.docs
            .where((d) => d.data()['isActive'] == true)
            .map((d) => d.data()['groupId']?.toString() ?? '')
            .where((s) => s.isNotEmpty)
            .toList();

    final posts = <_SocialPost>[];
    for (final groupId in myGroupIds) {
      final feedSnap =
          await _fs
              .collection('groupFeed')
              .where('groupId', isEqualTo: groupId)
              .get();
      for (final doc in feedSnap.docs) {
        final postId = doc.data()['postId']?.toString() ?? '';
        if (postId.isEmpty) continue;
        final postDoc =
            await FirebaseFirestore.instance
                .collection('socialPosts')
                .doc(postId)
                .get();
        if (postDoc.exists) {
          posts.add(_SocialPost.fromMap(postId, postDoc.data()!));
        }
      }
    }
    posts.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return posts;
  }

  // ── Actions ─────────────────────────────────────────────────────────────
  Future<void> _toggleLike(_SocialPost post) async {
    final likeDoc = FirebaseFirestore.instance
        .collection('postLikes')
        .doc(post.id)
        .collection('likes')
        .doc(_uid);
    final snap = await likeDoc.get();
    if (snap.exists) {
      await likeDoc.delete();
    } else {
      await likeDoc.set({'likedAt': DateTime.now().millisecondsSinceEpoch});
      if (post.authorId.isNotEmpty && post.authorId != _uid) {
        try {
          await FirebaseFirestore.instance
              .collection('notifications')
              .doc(post.authorId)
              .collection('items')
              .add({
                'type': 'like',
                'title':
                    '${FirebaseAuth.instance.currentUser?.displayName ?? 'Someone'} liked your post',
                'body': '',
                'fromUserId': _uid,
                'read': false,
                'createdAt': DateTime.now().millisecondsSinceEpoch,
                'payload': {'postId': post.id, 'authorId': post.authorId},
              });
        } catch (_) {}
      }
    }
    setState(() {
      _postsFuture = _fetchCombinedFeed();
    });
  }

  // ── Build ───────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final themeColor = isLight ? Colors.teal[900] : Colors.teal[100];

    return Scaffold(
      body: Column(
        children: [
          Expanded(
            child: FutureBuilder<List<_SocialPost>>(
              future: _postsFuture,
              builder: (context, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return _FeedSkeleton();
                }
                final posts = snap.data ?? [];
                if (posts.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'Get started',
                            style: TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                              color: themeColor,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Add friends and join groups to see their posts here.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Colors.grey[600],
                              fontSize: 15,
                            ),
                          ),
                          const SizedBox(height: 28),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              FilledButton.icon(
                                icon: const Icon(Symbols.people),
                                label: const Text('Add Friends'),
                                style: FilledButton.styleFrom(
                                  backgroundColor: themeColor,
                                ),
                                onPressed: widget.onAddFriends,
                              ),
                              const SizedBox(width: 12),
                              FilledButton.icon(
                                icon: const Icon(Symbols.groups),
                                label: const Text('Join Group'),
                                style: FilledButton.styleFrom(
                                  backgroundColor: themeColor,
                                ),
                                onPressed: widget.onJoinGroup,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
                  itemCount: posts.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder:
                      (_, i) => _PostItem(
                        post: posts[i],
                        themeColor: themeColor,
                        currentUid: _uid,
                        onLike: () => _toggleLike(posts[i]),
                      ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// ── Post Card ──────────────────────────────────────────────────────────────
class _PostItem extends StatefulWidget {
  final _SocialPost post;
  final Color? themeColor;
  final String currentUid;
  final VoidCallback onLike;

  const _PostItem({
    required this.post,
    required this.themeColor,
    required this.currentUid,
    required this.onLike,
  });

  @override
  State<_PostItem> createState() => _PostItemState();
}

class _PostItemState extends State<_PostItem> {
  bool _isExpanded = false;

  String _formatPostTimestamp(int createdAt) {
    final dt = DateTime.fromMillisecondsSinceEpoch(createdAt);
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

  List<LatLng> _parseRoutePoints(String? routePoints) {
    if (routePoints == null || routePoints.trim().isEmpty) return const [];
    try {
      final raw = jsonDecode(routePoints);
      if (raw is! List) return const [];
      return raw
          .whereType<Map>()
          .map(
            (p) => LatLng(
              ((p['lat'] as num?) ?? 0).toDouble(),
              ((p['lng'] as num?) ?? 0).toDouble(),
            ),
          )
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Widget _buildAvatar({
    required BuildContext context,
    required String displayName,
    required String? photoUrl,
  }) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final themeColor = isLight ? Colors.teal[900]! : Colors.teal[100]!;
    final textColor = isLight ? Colors.white : Colors.black;
    final initial = displayName.isNotEmpty ? displayName[0].toUpperCase() : 'U';

    Widget fallback = Text(
      initial,
      style: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.bold,
        color: textColor,
      ),
    );

    return CircleAvatar(
      radius: 20,
      backgroundColor: themeColor,
      child: ClipOval(
        child:
            photoUrl != null && photoUrl.isNotEmpty
                ? Image.network(
                  photoUrl,
                  width: 40,
                  height: 40,
                  fit: BoxFit.cover,
                  loadingBuilder: (context, child, loadingProgress) {
                    if (loadingProgress == null) return child;
                    return const _Skeleton(
                      width: 40,
                      height: 40,
                      borderRadius: 20,
                    );
                  },
                  errorBuilder: (_, __, ___) => fallback,
                )
                : fallback,
      ),
    );
  }

  Widget _buildMediaSection(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final media = <Widget>[];

    if (widget.post.imageUrl != null && widget.post.imageUrl!.isNotEmpty) {
      media.add(
        Container(
          height: 240,
          width: double.infinity,
          decoration: BoxDecoration(
            color: isLight ? Colors.grey[100] : Colors.grey[900],
            borderRadius: BorderRadius.circular(16),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Image.network(
              widget.post.imageUrl!,
              fit: BoxFit.cover,
              loadingBuilder: (context, child, loadingProgress) {
                if (loadingProgress == null) return child;
                return const _Skeleton(
                  width: double.infinity,
                  height: 240,
                  borderRadius: 16,
                );
              },
              errorBuilder:
                  (context, error, stackTrace) => Container(
                    color: isLight ? Colors.grey[100] : Colors.grey[900],
                  ),
            ),
          ),
        ),
      );
    }

    final route = _parseRoutePoints(
      widget.post.sharedSession?['routePoints']?.toString(),
    );
    if (route.isNotEmpty) {
      media.add(
        SizedBox(
          height: 240,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: GoogleMap(
              initialCameraPosition: CameraPosition(
                target: route.last,
                zoom: 14,
              ),
              polylines: {
                Polyline(
                  polylineId: const PolylineId('feed_route'),
                  points: route,
                  width: 5,
                  color: Colors.teal,
                ),
              },
              zoomControlsEnabled: false,
              scrollGesturesEnabled: false,
              rotateGesturesEnabled: false,
              tiltGesturesEnabled: false,
              myLocationButtonEnabled: false,
            ),
          ),
        ),
      );
    }

    if (media.isEmpty) return const SizedBox.shrink();
    if (media.length == 1) return media.first;

    return _FeedMediaCarousel(children: media);
  }

  @override
  Widget build(BuildContext context) {
    final timestamp = _formatPostTimestamp(widget.post.createdAt);

    return FutureBuilder<List<DocumentSnapshot>>(
      future: Future.wait([
        FirebaseFirestore.instance
            .collection('users')
            .doc(widget.post.authorId)
            .get(),
        FirebaseFirestore.instance
            .collection('socialUsers')
            .doc(widget.post.authorId)
            .get(),
      ]),
      builder: (context, snaps) {
        final userMap =
            snaps.hasData && snaps.data![0].exists
                ? snaps.data![0].data() as Map<String, dynamic>? ?? {}
                : <String, dynamic>{};
        final socialMap =
            snaps.hasData && snaps.data![1].exists
                ? snaps.data![1].data() as Map<String, dynamic>? ?? {}
                : <String, dynamic>{};

        final displayName = (userMap['displayName'] ?? 'User').toString();
        final username =
            socialMap['username']?.toString() ??
            displayName.toLowerCase().replaceAll(' ', '');
        final photoUrl = userMap['photoUrl']?.toString();

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GestureDetector(
                onTap:
                    () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder:
                            (_) =>
                                UserProfilePage(userId: widget.post.authorId),
                      ),
                    ),
                child: Row(
                  children: [
                    _buildAvatar(
                      context: context,
                      displayName: displayName,
                      photoUrl: photoUrl,
                    ),
                    const SizedBox(width: 12),
                    Column(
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
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if ((widget.post.imageUrl ?? '').isNotEmpty ||
                  widget.post.sharedSession != null) ...[
                const SizedBox(height: 12),
                _buildMediaSection(context),
              ],
              const SizedBox(height: 12),
              _buildInteractionRow(context),
              if (widget.post.content.trim().isNotEmpty) ...[
                const SizedBox(height: 8),
                _buildExpandableCaption(context, username, widget.post.content),
              ],
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.only(left: 4),
                child: Text(
                  timestamp,
                  style: TextStyle(fontSize: 11, color: Colors.grey[500]),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildExpandableCaption(
    BuildContext context,
    String username,
    String content,
  ) {
    final bool canExpand = content.length > 80 || content.contains('\n');
    final String displayContent =
        (_isExpanded || !canExpand)
            ? content
            : "${content.substring(0, 77)}...";

    return GestureDetector(
      onTap: canExpand ? () => setState(() => _isExpanded = true) : null,
      child: RichText(
        text: TextSpan(
          style: DefaultTextStyle.of(context).style.copyWith(fontSize: 14),
          children: [
            TextSpan(
              text: '$username ',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            TextSpan(text: displayContent),
            if (canExpand && !_isExpanded)
              const TextSpan(
                text: ' more',
                style: TextStyle(
                  color: Colors.grey,
                  fontWeight: FontWeight.bold,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildInteractionRow(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream:
          FirebaseFirestore.instance
              .collection('postLikes')
              .doc(widget.post.id)
              .collection('likes')
              .snapshots(),
      builder: (context, likeSnap) {
        int likeCount = widget.post.likeCount;
        bool isLiked = false;
        if (likeSnap.hasData) {
          likeCount = likeSnap.data!.docs.length;
          isLiked = likeSnap.data!.docs.any((d) => d.id == widget.currentUid);
        }
        return Row(
          children: [
            InkWell(
              onTap: widget.onLike,
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                child: Row(
                  children: [
                    Icon(
                      Symbols.favorite,
                      size: 18,
                      fill: 1,
                      color: isLiked ? Colors.red[400] : Colors.grey[500],
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '$likeCount',
                      style: TextStyle(color: Colors.grey[600], fontSize: 13),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 16),
            InkWell(
              onTap:
                  () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder:
                          (_) => PostDetailsPage(
                            postId: widget.post.id,
                            authorId: widget.post.authorId,
                          ),
                    ),
                  ),
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                child: Row(
                  children: [
                    Icon(
                      Symbols.chat_bubble,
                      size: 18,
                      fill: 1,
                      color: Colors.grey[500],
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${widget.post.commentCount}',
                      style: TextStyle(color: Colors.grey[600], fontSize: 13),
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

class _FeedMediaCarousel extends StatefulWidget {
  final List<Widget> children;

  const _FeedMediaCarousel({required this.children});

  @override
  State<_FeedMediaCarousel> createState() => _FeedMediaCarouselState();
}

class _FeedMediaCarouselState extends State<_FeedMediaCarousel> {
  int _activeIndex = 0;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          height: 240,
          child: PageView.builder(
            itemCount: widget.children.length,
            onPageChanged: (index) => setState(() => _activeIndex = index),
            itemBuilder: (_, index) => widget.children[index],
          ),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(widget.children.length, (index) {
            final active = _activeIndex == index;
            return AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              margin: const EdgeInsets.symmetric(horizontal: 3),
              height: 6,
              width: active ? 16 : 6,
              decoration: BoxDecoration(
                color: active ? Colors.teal : Colors.grey[400],
                borderRadius: BorderRadius.circular(8),
              ),
            );
          }),
        ),
      ],
    );
  }
}

// ── Model ──────────────────────────────────────────────────────────────────
class _SocialPost {
  final String id;
  final String authorId;
  final String content;
  final String type;
  final int createdAt;
  final int likeCount;
  final int commentCount;
  final String? imageUrl;
  final Map<String, dynamic>? sharedSession;

  const _SocialPost({
    required this.id,
    required this.authorId,
    required this.content,
    required this.type,
    required this.createdAt,
    required this.likeCount,
    required this.commentCount,
    required this.imageUrl,
    required this.sharedSession,
  });

  factory _SocialPost.fromMap(String id, Map<String, dynamic> m) => _SocialPost(
    id: id,
    authorId: m['authorId']?.toString() ?? '',
    content: m['content']?.toString() ?? '',
    type: m['type']?.toString() ?? 'update',
    createdAt: (m['createdAt'] as int?) ?? 0,
    likeCount: (m['likeCount'] as int?) ?? 0,
    commentCount: (m['commentCount'] as int?) ?? 0,
    imageUrl: m['imageUrl']?.toString(),
    sharedSession:
        m['sharedSession'] is Map
            ? Map<String, dynamic>.from(m['sharedSession'] as Map)
            : null,
  );
}

// ─── Feed skeleton ────────────────────────────────────────────────────────────

class _FeedSkeleton extends StatelessWidget {
  const _FeedSkeleton();

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      itemCount: 3,
      itemBuilder:
          (_, __) => Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _Skeleton(width: 40, height: 40, borderRadius: 20),
                    const SizedBox(width: 10),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _Skeleton(width: 120, height: 13),
                        const SizedBox(height: 5),
                        _Skeleton(width: 80, height: 11),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _Skeleton(
                  width: double.infinity,
                  height: 180,
                  borderRadius: 16,
                ),
                const SizedBox(height: 8),
                _Skeleton(width: 220, height: 13),
                const SizedBox(height: 5),
                _Skeleton(width: 160, height: 11),
              ],
            ),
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
