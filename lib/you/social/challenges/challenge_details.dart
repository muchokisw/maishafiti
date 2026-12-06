import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:maishafiti/services/theme_notifier.dart';
import '../profile/user_profile.dart';
import 'create_challenge.dart';

class ChallengeDetailsPage extends StatefulWidget {
  final String challengeId;
  const ChallengeDetailsPage({super.key, required this.challengeId});

  @override
  State<ChallengeDetailsPage> createState() => _ChallengeDetailsPageState();
}

class _ChallengeDetailsPageState extends State<ChallengeDetailsPage> {
  final _fs = FirebaseFirestore.instance;
  String get _uid => FirebaseAuth.instance.currentUser?.uid ?? '';

  Map<String, dynamic>? _challenge;
  List<Map<String, dynamic>> _leaderboard = [];
  List<Map<String, dynamic>> _filteredLeaderboard = [];
  bool _loading = true;
  String _searchQuery = '';

  final _searchCtrl = TextEditingController();
  final _searchFocusNode = FocusNode();
  bool _searchFocused = false;

  @override
  void initState() {
    super.initState();
    _searchFocusNode.addListener(
      () => setState(() => _searchFocused = _searchFocusNode.hasFocus),
    );
    _syncAndLoad();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  Future<void> _syncAndLoad() async {
    await _syncLeaderboard();
    await _loadData();
  }

  /// Reads each participant's dailyLogs, sums the challenge metric over the
  /// challenge date range, writes updated values to challengeParticipants and
  /// leaderboard nodes, then reloads the display.
  Future<void> _syncLeaderboard() async {
    final cSnap =
        await _fs.collection('challenges').doc(widget.challengeId).get();
    if (!cSnap.exists) return;
    final c = cSnap.data()!;

    final metric = c['metric']?.toString() ?? 'steps';
    final startMs = c['startDate'] is int ? c['startDate'] as int : 0;
    final endMs = c['endDate'] is int ? c['endDate'] as int : 0;
    if (startMs == 0 || endMs == 0) return;

    final startDate = DateTime.fromMillisecondsSinceEpoch(startMs);
    final endDate = DateTime.fromMillisecondsSinceEpoch(endMs);

    // Map metric name → dailyLog field key
    const metricField = {
      'steps': 'steps',
      'distance': 'distanceMeters',
      'calories': 'calories',
    };
    final field = metricField[metric] ?? metric;

    final pSnap =
        await _fs
            .collection('challengeParticipants')
            .where('challengeId', isEqualTo: widget.challengeId)
            .get();
    if (pSnap.docs.isEmpty) return;

    final scores = <String, num>{};

    for (final doc in pSnap.docs) {
      final uid = doc.data()['userId']?.toString() ?? '';
      if (uid.isEmpty) continue;
      final logsSnap =
          await FirebaseFirestore.instance
              .collection('dailyLogs')
              .doc(uid)
              .collection('entries')
              .get();
      if (logsSnap.docs.isEmpty) {
        scores[uid] = 0;
        continue;
      }
      num total = 0;
      for (final logDoc in logsSnap.docs) {
        try {
          final parts = logDoc.id.split('-');
          if (parts.length != 3) continue;
          final d = DateTime(
            int.parse(parts[0]),
            int.parse(parts[1]),
            int.parse(parts[2]),
          );
          if (d.isBefore(startDate) || d.isAfter(endDate)) continue;
          final logData = logDoc.data();
          final v = logData[field];
          if (v is num) total += v;
        } catch (_) {
          continue;
        }
      }
      scores[uid] = total;
    }

    // Sort by score descending to assign ranks
    final sorted =
        scores.entries.toList()..sort((a, b) => b.value.compareTo(a.value));

    final now = DateTime.now().millisecondsSinceEpoch;
    final batch = <Future>[];
    for (var i = 0; i < sorted.length; i++) {
      final uid = sorted[i].key;
      final value = sorted[i].value;
      final rank = i + 1;
      batch.add(
        _fs
            .collection('challengeParticipants')
            .doc('${widget.challengeId}_$uid')
            .update({'currentValue': value}),
      );
      batch.add(
        _fs.collection('leaderboard').doc('${widget.challengeId}_$uid').set({
          'challengeId': widget.challengeId,
          'userId': uid,
          'value': value,
          'rank': rank,
          'updatedAt': now,
        }),
      );
    }
    await Future.wait(batch);
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    // Load challenge details
    final cSnap =
        await _fs.collection('challenges').doc(widget.challengeId).get();
    final challengeData = cSnap.exists ? cSnap.data()! : <String, dynamic>{};

    // Load leaderboard
    final lbSnap =
        await _fs
            .collection('leaderboard')
            .where('challengeId', isEqualTo: widget.challengeId)
            .get();
    final leaderboardEntries = <Map<String, dynamic>>[];

    if (lbSnap.docs.isNotEmpty) {
      for (final doc in lbSnap.docs) {
        final data = doc.data();
        final uid = data['userId']?.toString() ?? '';
        if (uid.isEmpty) continue;

        // Fetch user display info
        final userSnap =
            await FirebaseFirestore.instance.collection('users').doc(uid).get();
        final socialSnap =
            await FirebaseFirestore.instance
                .collection('socialUsers')
                .doc(uid)
                .get();
        final userMap = userSnap.data() ?? <String, dynamic>{};
        final socialMap = socialSnap.data() ?? <String, dynamic>{};

        leaderboardEntries.add({
          'uid': uid,
          'rank': data['rank'] ?? 0,
          'value': data['value'] ?? 0,
          'updatedAt': data['updatedAt'],
          'displayName':
              userMap['displayName'] ?? socialMap['displayName'] ?? 'User',
          'username': socialMap['username'],
          'photoUrl':
              socialMap['avatarUrl'] ??
              userMap['photoUrl'] ??
              userMap['profilePicUrl'],
        });
      }
      // Sort by rank ascending
      leaderboardEntries.sort((a, b) {
        final ra = (a['rank'] as num?) ?? 999;
        final rb = (b['rank'] as num?) ?? 999;
        return ra.compareTo(rb);
      });
    } else {
      // Fall back to challengeParticipants sorted by currentValue
      final pSnap =
          await _fs
              .collection('challengeParticipants')
              .where('challengeId', isEqualTo: widget.challengeId)
              .get();
      for (final doc in pSnap.docs) {
        final data = doc.data();
        final uid = data['userId']?.toString() ?? '';
        if (uid.isEmpty) continue;
        final userSnap =
            await FirebaseFirestore.instance.collection('users').doc(uid).get();
        final socialSnap =
            await FirebaseFirestore.instance
                .collection('socialUsers')
                .doc(uid)
                .get();
        final userMap = userSnap.data() ?? <String, dynamic>{};
        final socialMap = socialSnap.data() ?? <String, dynamic>{};
        leaderboardEntries.add({
          'uid': uid,
          'rank': 0,
          'value': data['currentValue'] ?? 0,
          'displayName':
              userMap['displayName'] ?? socialMap['displayName'] ?? 'User',
          'username': socialMap['username'],
          'photoUrl':
              socialMap['avatarUrl'] ??
              userMap['photoUrl'] ??
              userMap['profilePicUrl'],
        });
      }
      // Rank by value descending
      leaderboardEntries.sort(
        (a, b) => (b['value'] as num).compareTo(a['value'] as num),
      );
      for (var i = 0; i < leaderboardEntries.length; i++) {
        leaderboardEntries[i]['rank'] = i + 1;
      }
    }

    if (!mounted) return;
    setState(() {
      _challenge = challengeData;
      _leaderboard = leaderboardEntries;
      _filteredLeaderboard = leaderboardEntries;
      _loading = false;
    });
  }

  void _filterLeaderboard(String query) {
    final q = query.trim().toLowerCase();
    setState(() {
      _searchQuery = query;
      if (q.isEmpty) {
        _filteredLeaderboard = _leaderboard;
      } else {
        _filteredLeaderboard =
            _leaderboard.where((e) {
              final name = (e['displayName'] ?? '').toString().toLowerCase();
              final uname = (e['username'] ?? '').toString().toLowerCase();
              return name.contains(q) || uname.contains(q);
            }).toList();
      }
    });
  }

  String _metricLabel() {
    if (_challenge == null) return '';
    final target = _challenge!['target'];
    final unit = _challenge!['unit']?.toString() ?? '';
    final metric = _challenge!['metric']?.toString() ?? '';
    if (metric.isEmpty && unit.isEmpty) return '';
    final unitPart = unit.isNotEmpty ? unit : metric;
    final formatted =
        target is num
            ? NumberFormat('#,###').format(target.round())
            : '$target';
    return '$formatted $unitPart';
  }

  String _dateRange() {
    if (_challenge == null) return '';
    final start = _challenge!['startDate'];
    final end = _challenge!['endDate'];
    if (start == null || end == null) return '';
    final s = DateTime.fromMillisecondsSinceEpoch(start is int ? start : 0);
    final e = DateTime.fromMillisecondsSinceEpoch(end is int ? end : 0);
    String fmt(DateTime d) =>
        '${d.day} ${['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'][d.month - 1]} ${d.year}';
    return '${fmt(s)} – ${fmt(e)}';
  }

  Color _rankColor(int rank) {
    if (rank == 1) return const Color(0xFFFFD700); // gold
    if (rank == 2) return const Color(0xFFC0C0C0); // silver
    if (rank == 3) return const Color(0xFFCD7F32); // bronze
    return Colors.grey;
  }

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
        toolbarHeight: 72,
        actions: [
          ValueListenableBuilder<ThemeMode>(
            valueListenable: ThemeNotifier.themeMode,
            builder:
                (context, mode, _) => IconButton(
                  icon: Icon(
                    mode == ThemeMode.light
                        ? Icons.brightness_4
                        : Icons.brightness_6,
                    color: themeColor,
                  ),
                  onPressed: ThemeNotifier.toggleTheme,
                ),
          ),
          const SizedBox(width: 16),
        ],
      ),
      body:
          _loading
              ? _ChallengeDetailsSkeleton(isLight: isLight)
              : CustomScrollView(
                slivers: [
                  // ── Challenge header ────────────────────────────────────
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          () {
                            final imageUrl =
                                _challenge?['imageUrl']?.toString() ?? '';
                            if (imageUrl.isNotEmpty) {
                              return ClipRRect(
                                borderRadius: BorderRadius.circular(16),
                                child: Image.network(
                                  imageUrl,
                                  height: 180,
                                  width: double.infinity,
                                  fit: BoxFit.cover,
                                  loadingBuilder: (
                                    context,
                                    child,
                                    loadingProgress,
                                  ) {
                                    if (loadingProgress == null) return child;
                                    return Container(
                                      height: 180,
                                      width: double.infinity,
                                      decoration: BoxDecoration(
                                        color: themeColor.withOpacity(0.1),
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                      child: Center(
                                        child: CircularProgressIndicator(
                                          value:
                                              loadingProgress
                                                          .expectedTotalBytes !=
                                                      null
                                                  ? loadingProgress
                                                          .cumulativeBytesLoaded /
                                                      loadingProgress
                                                          .expectedTotalBytes!
                                                  : null,
                                          color: themeColor,
                                          strokeWidth: 2,
                                        ),
                                      ),
                                    );
                                  },
                                  errorBuilder:
                                      (_, __, ___) => Container(
                                        height: 180,
                                        decoration: BoxDecoration(
                                          color: themeColor.withOpacity(0.1),
                                          borderRadius: BorderRadius.circular(
                                            16,
                                          ),
                                        ),
                                        child: Icon(
                                          Symbols.emoji_events,
                                          size: 48,
                                          color: themeColor,
                                        ),
                                      ),
                                ),
                              );
                            }
                            return CircleAvatar(
                              radius: 40,
                              backgroundColor: themeColor.withOpacity(0.15),
                              child: Icon(
                                Symbols.emoji_events,
                                size: 40,
                                color: themeColor,
                              ),
                            );
                          }(),
                          const SizedBox(height: 12),
                          Text(
                            _challenge?['title']?.toString() ?? 'Challenge',
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          if ((_challenge?['description'] ?? '')
                              .toString()
                              .isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              _challenge!['description'].toString(),
                              style: TextStyle(
                                color: Colors.grey[600],
                                fontSize: 14,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ],
                          const SizedBox(height: 8),
                          if (_metricLabel().isNotEmpty) ...[
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Symbols.flag,
                                  size: 14,
                                  color: Colors.grey[600],
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  _metricLabel(),
                                  style: TextStyle(
                                    color: Colors.grey[600],
                                    fontSize: 14,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                          ],
                          if (_dateRange().isNotEmpty) ...[
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Symbols.calendar_month,
                                  size: 14,
                                  color: Colors.grey[600],
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  _dateRange(),
                                  style: TextStyle(
                                    color: Colors.grey[600],
                                    fontSize: 14,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                          ],
                          if (_challenge?['createdBy'] == _uid) ...[
                            const SizedBox(height: 8),
                            FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: themeColor,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(24),
                                ),
                              ),
                              icon: const Icon(Symbols.edit, size: 16),
                              label: const Text('Edit'),
                              onPressed: () async {
                                final updated = await Navigator.push<bool>(
                                  context,
                                  MaterialPageRoute(
                                    builder:
                                        (_) => CreateChallengePage(
                                          challenge: _challenge,
                                          challengeId: widget.challengeId,
                                        ),
                                  ),
                                );
                                if (updated == true && mounted) {
                                  _syncAndLoad();
                                }
                              },
                            ),
                          ],
                          const SizedBox(height: 24),
                          TextField(
                            controller: _searchCtrl,
                            focusNode: _searchFocusNode,
                            textAlign:
                                _searchFocused || _searchQuery.isNotEmpty
                                    ? TextAlign.start
                                    : TextAlign.center,
                            onChanged: _filterLeaderboard,
                            decoration: InputDecoration(
                              hintText: null,
                              prefixIcon: Icon(
                                Symbols.search,
                                color: themeColor,
                              ),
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
                          ),
                          const SizedBox(height: 8),
                        ],
                      ),
                    ),
                  ),

                  // ── Leaderboard list ─────────────────────────────────────
                  _filteredLeaderboard.isEmpty
                      ? SliverFillRemaining(
                        hasScrollBody: false,
                        child: Center(
                          child: Text(
                            _searchQuery.isNotEmpty
                                ? 'No participants found'
                                : 'No participants yet',
                            style: TextStyle(
                              color: Colors.grey[500],
                              fontSize: 15,
                            ),
                          ),
                        ),
                      )
                      : SliverList(
                        delegate: SliverChildBuilderDelegate((context, i) {
                          final e = _filteredLeaderboard[i];
                          final rank = (e['rank'] as num?)?.toInt() ?? (i + 1);
                          final value = e['value'];
                          final unit = _challenge?['unit']?.toString() ?? '';
                          final displayName =
                              e['displayName']?.toString() ?? 'User';
                          final username = e['username']?.toString();
                          final photoUrl = e['photoUrl']?.toString() ?? '';
                          final initial =
                              displayName.isNotEmpty
                                  ? displayName[0].toUpperCase()
                                  : '?';
                          final isMe = e['uid'] == _uid;
                          final rankColor = _rankColor(rank);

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
                                        (_) =>
                                            UserProfilePage(userId: e['uid']),
                                  ),
                                ),
                            leading: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                // Rank number
                                SizedBox(
                                  width: 28,
                                  child: Text(
                                    '$rank',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                      color:
                                          rank <= 3
                                              ? rankColor
                                              : Colors.grey[500],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                CircleAvatar(
                                  radius: 22,
                                  backgroundColor: themeColor,
                                  backgroundImage:
                                      photoUrl.isNotEmpty
                                          ? NetworkImage(photoUrl)
                                          : null,
                                  child:
                                      photoUrl.isEmpty
                                          ? Text(
                                            initial,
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
                              ],
                            ),
                            title: Row(
                              children: [
                                Text(
                                  displayName,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: isMe ? themeColor : null,
                                  ),
                                ),
                                if (isMe) ...[
                                  const SizedBox(width: 6),
                                  Text(
                                    '(You)',
                                    style: TextStyle(
                                      color: themeColor,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            subtitle:
                                username != null
                                    ? Text(
                                      username,
                                      style: TextStyle(
                                        color: Colors.grey[600],
                                        fontSize: 13,
                                      ),
                                    )
                                    : null,
                            trailing: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  value is num
                                      ? NumberFormat(
                                        '#,###',
                                      ).format(value.round())
                                      : '$value',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                    color: themeColor,
                                  ),
                                ),
                                Text(
                                  unit,
                                  style: TextStyle(
                                    color: Colors.grey[500],
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }, childCount: _filteredLeaderboard.length),
                      ),
                  const SliverToBoxAdapter(child: SizedBox(height: 32)),
                ],
              ),
    );
  }
}

// ─── Skeleton ────────────────────────────────────────────────────────────────

class _ChallengeDetailsSkeleton extends StatefulWidget {
  final bool isLight;
  const _ChallengeDetailsSkeleton({required this.isLight});
  @override
  State<_ChallengeDetailsSkeleton> createState() =>
      _ChallengeDetailsSkeletonState();
}

class _ChallengeDetailsSkeletonState extends State<_ChallengeDetailsSkeleton>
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
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 100),
          children: [
            // Banner image area
            _box(double.infinity, 180, c, r: 16),
            const SizedBox(height: 20),
            // Title
            Center(child: _box(180, 20, c)),
            const SizedBox(height: 10),
            // Subtitle
            Center(child: _box(240, 13, c)),
            const SizedBox(height: 6),
            Center(child: _box(200, 13, c)),
            const SizedBox(height: 24),
            // Stats row
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                Column(
                  children: [
                    _box(50, 18, c),
                    const SizedBox(height: 5),
                    _box(70, 11, c),
                  ],
                ),
                Column(
                  children: [
                    _box(50, 18, c),
                    const SizedBox(height: 5),
                    _box(70, 11, c),
                  ],
                ),
                Column(
                  children: [
                    _box(50, 18, c),
                    const SizedBox(height: 5),
                    _box(70, 11, c),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 28),
            // Participants header
            _box(130, 14, c),
            const SizedBox(height: 14),
            // Participant rows
            ...List.generate(
              6,
              (_) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  children: [
                    _box(40, 40, c, r: 20),
                    const SizedBox(width: 12),
                    _box(140, 13, c),
                    const Spacer(),
                    _box(50, 13, c),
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
