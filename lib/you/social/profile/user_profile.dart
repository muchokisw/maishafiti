import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../../../services/theme_notifier.dart';
import '../feed/post.dart';
import '../../notifications/conversation.dart';

class UserProfilePage extends StatefulWidget {
  final String userId;

  const UserProfilePage({super.key, required this.userId});

  @override
  State<UserProfilePage> createState() => _UserProfilePageState();
}

class _UserProfilePageState extends State<UserProfilePage> {
  final _fs = FirebaseFirestore.instance;

  String get _currentUid => FirebaseAuth.instance.currentUser?.uid ?? '';
  bool get _isOwnProfile => widget.userId == _currentUid;

  bool _loading = true;
  String _displayName = '';
  String _username = '';
  String _bio = '';
  String _photoUrl = '';
  int _friendCount = 0;
  int _groupCount = 0;
  bool _isFriend = false;
  bool _requestSent = false;
  List<_ProfilePost> _posts = [];

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  Future<void> _loadAll() async {
    setState(() => _loading = true);

    final results = await Future.wait<dynamic>([
      FirebaseFirestore.instance.collection('users').doc(widget.userId).get(),
      FirebaseFirestore.instance
          .collection('socialUsers')
          .doc(widget.userId)
          .get(),
      FirebaseFirestore.instance
          .collection('socialPosts')
          .where('authorId', isEqualTo: widget.userId)
          .get(),
      _fs
          .collection('groupMembers')
          .where('userId', isEqualTo: widget.userId)
          .where('isActive', isEqualTo: true)
          .get(),
      _fs.collection('friends').doc(widget.userId).collection('list').get(),
      if (!_isOwnProfile)
        _fs
            .collection('friendRequests')
            .doc('${widget.userId}_$_currentUid')
            .get(),
    ]);

    final userSnap = results[0] as DocumentSnapshot;
    final socialSnap = results[1] as DocumentSnapshot;
    final postsSnap = results[2] as QuerySnapshot<Map<String, dynamic>>;
    final groupMembersSnap = results[3] as QuerySnapshot<Map<String, dynamic>>;
    final friendsSnap = results[4] as QuerySnapshot<Map<String, dynamic>>;

    final userMap = userSnap.data() as Map<String, dynamic>? ?? {};
    final socialMap = socialSnap.data() as Map<String, dynamic>? ?? {};

    final displayName =
        (userMap['displayName'] ?? socialMap['displayName'] ?? 'User')
            .toString();
    final username =
        socialMap['username']?.toString() ??
        displayName.toLowerCase().replaceAll(' ', '');
    final bio = socialMap['bio']?.toString() ?? '';
    final photoUrl =
        (userMap['photoUrl']?.toString() ?? '').isNotEmpty
            ? userMap['photoUrl'].toString()
            : (socialMap['avatarUrl']?.toString() ?? '');

    // Friend count from friends/{userId}/list subcollection
    int friendCount = friendsSnap.docs.length;

    // Group count
    int groupCount = groupMembersSnap.docs.length;

    // Check friendship
    bool isFriend = false;
    if (!_isOwnProfile) {
      isFriend = friendsSnap.docs.any((d) => d.id == _currentUid);
    }

    // Check if request already sent
    bool requestSent = false;
    if (!_isOwnProfile && results.length > 5) {
      requestSent = (results[5] as DocumentSnapshot).exists;
    }

    // Posts
    final posts = <_ProfilePost>[];
    for (final doc in postsSnap.docs) {
      posts.add(_ProfilePost.fromMap(doc.id, widget.userId, doc.data()));
    }
    posts.sort((a, b) => b.createdAt.compareTo(a.createdAt));

    if (!mounted) return;
    setState(() {
      _displayName = displayName;
      _username = username;
      _bio = bio;
      _photoUrl = photoUrl;
      _friendCount = friendCount;
      _groupCount = groupCount;
      _isFriend = isFriend;
      _requestSent = requestSent;
      _posts = posts;
      _loading = false;
    });
  }

  Future<void> _sendFriendRequest() async {
    await _fs
        .collection('friendRequests')
        .doc('${widget.userId}_$_currentUid')
        .set({
          'toUserId': widget.userId,
          'fromUserId': _currentUid,
          'sentAt': DateTime.now().millisecondsSinceEpoch,
          'status': 'pending',
        });
    if (!mounted) return;
    setState(() => _requestSent = true);
  }

  Future<void> _toggleLike(String postId) async {
    final likeDoc = FirebaseFirestore.instance
        .collection('postLikes')
        .doc(postId)
        .collection('likes')
        .doc(_currentUid);
    final snap = await likeDoc.get();
    if (snap.exists) {
      await likeDoc.delete();
    } else {
      await likeDoc.set({'likedAt': DateTime.now().millisecondsSinceEpoch});
    }
    _loadAll();
  }

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final themeColor = isLight ? Colors.teal[900]! : Colors.teal[100]!;
    final textColor = isLight ? Colors.white : Colors.black;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios, color: themeColor),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: null,
        centerTitle: true,
        toolbarHeight: 72,
        actions: [
          if (!_isOwnProfile)
            IconButton(
              icon: Icon(Icons.chat_bubble, color: themeColor),
              tooltip: 'Message',
              onPressed: () {
                final convId = ([_currentUid, widget.userId]..sort()).join('_');
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder:
                        (_) => ConversationPage(
                          conversationId: convId,
                          otherUid: widget.userId,
                          otherName: _displayName,
                          otherAvatar: _photoUrl,
                        ),
                  ),
                );
              },
            ),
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
      body:
          _loading
              ? _UserProfileSkeleton(isLight: isLight)
              : ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
                children: [
                  // ── Avatar ──────────────────────────────────────────────
                  Center(
                    child: CircleAvatar(
                      radius: 48,
                      backgroundColor: themeColor,
                      child:
                          _photoUrl.isNotEmpty
                              ? ClipOval(
                                child: Image.network(
                                  _photoUrl,
                                  width: 96,
                                  height: 96,
                                  fit: BoxFit.cover,
                                  errorBuilder:
                                      (_, __, ___) => Text(
                                        _displayName.isNotEmpty
                                            ? _displayName[0].toUpperCase()
                                            : 'U',
                                        style: TextStyle(
                                          fontSize: 36,
                                          fontWeight: FontWeight.bold,
                                          color: textColor,
                                        ),
                                      ),
                                ),
                              )
                              : Text(
                                _displayName.isNotEmpty
                                    ? _displayName[0].toUpperCase()
                                    : 'U',
                                style: TextStyle(
                                  fontSize: 36,
                                  fontWeight: FontWeight.bold,
                                  color: textColor,
                                ),
                              ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // ── Name ─────────────────────────────────────────────────
                  Center(
                    child: Text(
                      _displayName,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Center(
                    child: Text(
                      _username,
                      style: TextStyle(fontSize: 14, color: Colors.grey[600]),
                    ),
                  ),

                  // ── Bio ───────────────────────────────────────────────────
                  if (_bio.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Center(
                      child: Text(
                        _bio,
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 14, color: Colors.grey[600]),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),

                  // ── Stats ─────────────────────────────────────────────────
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _StatChip(
                        value: _friendCount,
                        label: _friendCount == 1 ? 'Friend' : 'Friends',
                        themeColor: themeColor,
                      ),
                      const SizedBox(width: 24),
                      _StatChip(
                        value: _groupCount,
                        label: _groupCount == 1 ? 'Group' : 'Groups',
                        themeColor: themeColor,
                      ),
                    ],
                  ),

                  // ── Add Friend button ─────────────────────────────────────
                  if (!_isOwnProfile) ...[
                    const SizedBox(height: 16),
                    Center(
                      child:
                          _isFriend
                              ? FilledButton.icon(
                                onPressed: null,
                                style: FilledButton.styleFrom(
                                  backgroundColor: themeColor.withOpacity(0.4),
                                ),
                                icon: const Icon(Symbols.check),
                                label: const Text('Friends'),
                              )
                              : _requestSent
                              ? FilledButton.icon(
                                onPressed: null,
                                style: FilledButton.styleFrom(
                                  backgroundColor: themeColor.withOpacity(0.4),
                                ),
                                icon: const Icon(Symbols.check),
                                label: const Text('Request Sent'),
                              )
                              : FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: themeColor,
                                ),
                                onPressed: _sendFriendRequest,
                                icon: const Icon(Symbols.person_add),
                                label: const Text('Add Friend'),
                              ),
                    ),
                  ],

                  const SizedBox(height: 24),

                  // ── Posts ─────────────────────────────────────────────────
                  if (_posts.isEmpty)
                    Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 32),
                        child: Text(
                          'No posts yet.',
                          style: TextStyle(color: Colors.grey[500]),
                        ),
                      ),
                    )
                  else
                    ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: _posts.length,
                      separatorBuilder:
                          (_, __) =>
                              Divider(color: Colors.grey[300], height: 24),
                      itemBuilder:
                          (_, i) => _ProfilePostItem(
                            post: _posts[i],
                            themeColor: themeColor,
                            currentUid: _currentUid,
                            displayName: _displayName,
                            username: _username,
                            photoUrl: _photoUrl,

                            onLike: () => _toggleLike(_posts[i].id),
                          ),
                    ),
                ],
              ),
    );
  }
}

// ── Stat chip ──────────────────────────────────────────────────────────────
class _StatChip extends StatelessWidget {
  final int value;
  final String label;
  final Color themeColor;

  const _StatChip({
    required this.value,
    required this.label,
    required this.themeColor,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          '$value',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: themeColor,
          ),
        ),
        Text(label, style: TextStyle(fontSize: 13, color: Colors.grey[600])),
      ],
    );
  }
}

// ── Post item ──────────────────────────────────────────────────────────────
class _ProfilePostItem extends StatefulWidget {
  final _ProfilePost post;
  final Color themeColor;
  final String currentUid;
  final String displayName;
  final String username;
  final String photoUrl;
  final VoidCallback onLike;

  const _ProfilePostItem({
    required this.post,
    required this.themeColor,
    required this.currentUid,
    required this.displayName,
    required this.username,
    required this.photoUrl,
    required this.onLike,
  });

  @override
  State<_ProfilePostItem> createState() => _ProfilePostItemState();
}

class _ProfilePostItemState extends State<_ProfilePostItem> {
  bool _isExpanded = false;

  String _formatTimestamp(int ms) {
    final dt = DateTime.fromMillisecondsSinceEpoch(ms);
    final diff = DateTime.now().difference(dt);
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

  Widget _buildAvatar(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final themeColor = isLight ? Colors.teal[900]! : Colors.teal[100]!;
    final textColor = isLight ? Colors.white : Colors.black;
    final initial =
        widget.displayName.isNotEmpty
            ? widget.displayName[0].toUpperCase()
            : 'U';

    return CircleAvatar(
      radius: 20,
      backgroundColor: themeColor,
      child:
          widget.photoUrl.isNotEmpty
              ? ClipOval(
                child: Image.network(
                  widget.photoUrl,
                  width: 40,
                  height: 40,
                  fit: BoxFit.cover,
                  errorBuilder:
                      (_, __, ___) => Text(
                        initial,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: textColor,
                        ),
                      ),
                ),
              )
              : Text(
                initial,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: textColor,
                ),
              ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final timestamp = _formatTimestamp(widget.post.createdAt);
    final content = widget.post.text;
    final canExpand = content.length > 80 || content.contains('\n');
    final displayContent =
        (_isExpanded || !canExpand)
            ? content
            : '${content.substring(0, 77)}...';

    final route = _parseRoutePoints(
      widget.post.sharedSession?['routePoints']?.toString(),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header row
          Row(
            children: [
              _buildAvatar(context),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.displayName,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                  Text(
                    widget.username,
                    style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                  ),
                ],
              ),
            ],
          ),

          // Image
          if ((widget.post.imageUrl ?? '').isNotEmpty) ...[
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.network(
                widget.post.imageUrl!,
                height: 240,
                width: double.infinity,
                fit: BoxFit.cover,
              ),
            ),
          ],

          // Route map
          if (route.isNotEmpty) ...[
            const SizedBox(height: 12),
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
                      polylineId: const PolylineId('profile_route'),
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
          ],

          const SizedBox(height: 12),

          // Interaction row
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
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
                isLiked = likeSnap.data!.docs.any(
                  (d) => d.id == widget.currentUid,
                );
              }
              return Row(
                children: [
                  InkWell(
                    onTap: widget.onLike,
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 4,
                      ),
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
                            style: TextStyle(
                              color: Colors.grey[600],
                              fontSize: 13,
                            ),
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
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 4,
                      ),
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
                            style: TextStyle(
                              color: Colors.grey[600],
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          ),

          // Caption
          if (content.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            GestureDetector(
              onTap:
                  canExpand ? () => setState(() => _isExpanded = true) : null,
              child: RichText(
                text: TextSpan(
                  style: DefaultTextStyle.of(
                    context,
                  ).style.copyWith(fontSize: 14),
                  children: [
                    TextSpan(
                      text: '${widget.username} ',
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
            ),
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
  }
}

// ── Model ──────────────────────────────────────────────────────────────────
class _ProfilePost {
  final String id;
  final String authorId;
  final String text;
  final int createdAt;
  final int likeCount;
  final int commentCount;
  final String? imageUrl;
  final Map<String, dynamic>? sharedSession;

  const _ProfilePost({
    required this.id,
    required this.authorId,
    required this.text,
    required this.createdAt,
    required this.likeCount,
    required this.commentCount,
    required this.imageUrl,
    required this.sharedSession,
  });

  factory _ProfilePost.fromMap(
    String id,
    String authorId,
    Map<String, dynamic> m,
  ) => _ProfilePost(
    id: id,
    authorId: authorId,
    text: m['content']?.toString() ?? '',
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

// ─── Skeleton ────────────────────────────────────────────────────────────────

class _UserProfileSkeleton extends StatefulWidget {
  final bool isLight;
  const _UserProfileSkeleton({required this.isLight});
  @override
  State<_UserProfileSkeleton> createState() => _UserProfileSkeletonState();
}

class _UserProfileSkeletonState extends State<_UserProfileSkeleton>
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
            // Avatar
            Center(child: _box(96, 96, c, r: 48)),
            const SizedBox(height: 14),
            // Name
            Center(child: _box(130, 16, c)),
            const SizedBox(height: 8),
            // Username
            Center(child: _box(90, 13, c)),
            const SizedBox(height: 10),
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
                Column(
                  children: [
                    _box(40, 18, c),
                    const SizedBox(height: 5),
                    _box(60, 11, c),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 20),
            // Action buttons placeholder
            Row(
              children: [
                Expanded(child: _box(double.infinity, 40, c, r: 20)),
                const SizedBox(width: 12),
                Expanded(child: _box(double.infinity, 40, c, r: 20)),
              ],
            ),
            const SizedBox(height: 24),
            // Post cards
            ...List.generate(
              3,
              (_) => Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: _box(double.infinity, 120, c, r: 16),
              ),
            ),
          ],
        );
      },
    );
  }
}
