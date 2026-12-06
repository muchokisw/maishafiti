import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'challenge_details.dart';

class ChallengesPage extends StatefulWidget {
  const ChallengesPage({super.key});

  @override
  State<ChallengesPage> createState() => ChallengesPageState();
}

class ChallengesPageState extends State<ChallengesPage> {
  final _fs = FirebaseFirestore.instance;
  String get _uid => FirebaseAuth.instance.currentUser?.uid ?? '';

  String _activeTab = 'mine'; // 'mine' | 'discover'
  String _searchQuery = '';
  final Set<String> _joinedIds = {};

  final FocusNode _discoverFocusNode = FocusNode();
  bool _discoverFocused = false;

  @override
  void initState() {
    super.initState();
    _discoverFocusNode.addListener(
      () => setState(() => _discoverFocused = _discoverFocusNode.hasFocus),
    );
    _loadJoinedIds();
  }

  @override
  void dispose() {
    _discoverFocusNode.dispose();
    super.dispose();
  }

  Future<void> _loadJoinedIds() async {
    final snap =
        await _fs
            .collection('challengeParticipants')
            .where('userId', isEqualTo: _uid)
            .get();
    if (!mounted) return;
    final joined =
        snap.docs
            .map((d) => d.data()['challengeId']?.toString() ?? '')
            .where((s) => s.isNotEmpty)
            .toSet();
    if (mounted) setState(() => _joinedIds.addAll(joined));
  }

  Future<List<Map<String, dynamic>>> _fetchMyChallenges() async {
    final snap =
        await _fs
            .collection('challengeParticipants')
            .where('userId', isEqualTo: _uid)
            .get();
    if (snap.docs.isEmpty) return [];
    final result = <Map<String, dynamic>>[];
    for (final doc in snap.docs) {
      final challengeId = doc.data()['challengeId']?.toString() ?? '';
      if (challengeId.isEmpty) continue;
      final cSnap = await _fs.collection('challenges').doc(challengeId).get();
      if (cSnap.exists) {
        final data = cSnap.data()!;
        if ((data['title'] ?? '').toString().trim().isEmpty) continue;
        result.add({'id': challengeId, ...data});
      }
    }
    return result;
  }

  Future<List<Map<String, dynamic>>> _fetchDiscoverChallenges() async {
    final snap =
        await _fs
            .collection('challenges')
            .where('isActive', isEqualTo: true)
            .get();
    final query = _searchQuery.trim().toLowerCase();
    final result = <Map<String, dynamic>>[];
    for (final doc in snap.docs) {
      final data = doc.data();
      final title = (data['title'] ?? '').toString();
      if (title.trim().isEmpty) continue;
      if (query.isNotEmpty && !title.toLowerCase().contains(query)) continue;
      result.add({'id': doc.id, ...data});
    }
    return result;
  }

  Future<void> _joinChallenge(String challengeId) async {
    await _fs
        .collection('challengeParticipants')
        .doc('${challengeId}_$_uid')
        .set({
          'challengeId': challengeId,
          'userId': _uid,
          'joinedAt': DateTime.now().millisecondsSinceEpoch,
          'currentValue': 0,
          'completed': false,
        });
    if (mounted) setState(() => _joinedIds.add(challengeId));
  }

  String _metricLabel(Map<String, dynamic> c) {
    final target = c['target'];
    final unit = c['unit']?.toString() ?? '';
    final metric = c['metric']?.toString() ?? '';
    if (metric.isEmpty && unit.isEmpty) return '';
    final unitPart = unit.isNotEmpty ? unit : metric;
    final formatted =
        target is num
            ? NumberFormat('#,###').format(target.round())
            : '$target';
    return '$formatted $unitPart';
  }

  String _dateRange(Map<String, dynamic> c) {
    final start = c['startDate'];
    final end = c['endDate'];
    if (start == null || end == null) return '';
    final s = DateTime.fromMillisecondsSinceEpoch(start is int ? start : 0);
    final e = DateTime.fromMillisecondsSinceEpoch(end is int ? end : 0);
    String fmt(DateTime d) =>
        '${d.day} ${['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'][d.month - 1]}';
    return '${fmt(s)} – ${fmt(e)}';
  }

  Widget _challengeTile(
    BuildContext context,
    Map<String, dynamic> c,
    Color themeColor, {
    bool showJoinButton = false,
  }) {
    final id = c['id'] as String;
    final title = c['title']?.toString() ?? 'Untitled';
    final metricLabel = _metricLabel(c);
    final dateRange = _dateRange(c);
    final imageUrl = c['imageUrl']?.toString() ?? '';
    final initial = title.isNotEmpty ? title[0].toUpperCase() : '?';
    final isJoined = _joinedIds.contains(id);

    return ListTile(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      onTap:
          () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => ChallengeDetailsPage(challengeId: id),
            ),
          ),
      leading: CircleAvatar(
        radius: 26,
        backgroundColor: themeColor.withOpacity(0.15),
        backgroundImage: imageUrl.isNotEmpty ? NetworkImage(imageUrl) : null,
        child:
            imageUrl.isEmpty
                ? Text(
                  initial,
                  style: TextStyle(
                    color: themeColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                )
                : null,
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (metricLabel.isNotEmpty)
            Text(
              metricLabel,
              style: TextStyle(color: Colors.grey[500], fontSize: 12),
            ),
          if (dateRange.isNotEmpty)
            Text(
              dateRange,
              style: TextStyle(color: Colors.grey[500], fontSize: 12),
            ),
        ],
      ),
      trailing:
          showJoinButton
              ? (isJoined
                  ? FilledButton.icon(
                    onPressed: null,
                    style: FilledButton.styleFrom(
                      backgroundColor: themeColor.withOpacity(0.4),
                    ),
                    icon: const Icon(Symbols.check, size: 16),
                    label: const Text('Joined'),
                  )
                  : FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: themeColor),
                    onPressed: () => _joinChallenge(id),
                    child: const Text('Join'),
                  ))
              : Icon(Icons.chevron_right, color: Colors.grey[400]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final themeColor = isLight ? Colors.teal[900]! : Colors.teal[100]!;

    return Scaffold(
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _tab('Challenges', 'mine', themeColor),
                const SizedBox(width: 8),
                _tab('Discover', 'discover', themeColor),
              ],
            ),
          ),
          if (_activeTab == 'discover') ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
              child: TextField(
                focusNode: _discoverFocusNode,
                textAlign:
                    _discoverFocused || _searchQuery.isNotEmpty
                        ? TextAlign.start
                        : TextAlign.center,
                onChanged: (v) => setState(() => _searchQuery = v),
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
                    borderSide: BorderSide(color: themeColor, width: 2),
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
                _activeTab == 'mine'
                    ? FutureBuilder<List<Map<String, dynamic>>>(
                      future: _fetchMyChallenges(),
                      builder: (context, snap) {
                        if (snap.connectionState == ConnectionState.waiting) {
                          return const _ListSkeleton();
                        }
                        final items = snap.data ?? [];
                        if (items.isEmpty) {
                          return Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Symbols.emoji_events,
                                  size: 72,
                                  color: Colors.grey[300],
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  'No challenges yet',
                                  style: TextStyle(
                                    color: Colors.grey[500],
                                    fontSize: 18,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Join a challenge from Discover or\ncreate your own.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Colors.grey[400],
                                    fontSize: 14,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }
                        return ListView.separated(
                          padding: const EdgeInsets.fromLTRB(8, 8, 8, 124),
                          itemCount: items.length,
                          separatorBuilder:
                              (_, __) => const SizedBox(height: 0),
                          itemBuilder:
                              (_, i) =>
                                  _challengeTile(context, items[i], themeColor),
                        );
                      },
                    )
                    : FutureBuilder<List<Map<String, dynamic>>>(
                      future: _fetchDiscoverChallenges(),
                      builder: (context, snap) {
                        if (snap.connectionState == ConnectionState.waiting) {
                          return const _ListSkeleton();
                        }
                        final items = snap.data ?? [];
                        if (items.isEmpty) {
                          return Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Symbols.emoji_events,
                                  size: 72,
                                  color: Colors.grey[300],
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  _searchQuery.trim().isEmpty
                                      ? 'No active challenges'
                                      : 'No challenges found',
                                  style: TextStyle(
                                    color: Colors.grey[500],
                                    fontSize: 18,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  _searchQuery.trim().isEmpty
                                      ? 'Challenges will appear here\nwhen they become available.'
                                      : 'Try a different search term.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Colors.grey[400],
                                    fontSize: 14,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }
                        return ListView.separated(
                          padding: const EdgeInsets.fromLTRB(8, 8, 8, 124),
                          itemCount: items.length,
                          separatorBuilder:
                              (_, __) => const SizedBox(height: 0),
                          itemBuilder:
                              (_, i) => _challengeTile(
                                context,
                                items[i],
                                themeColor,
                                showJoinButton: true,
                              ),
                        );
                      },
                    ),
          ),
        ],
      ),
    );
  }

  Widget _tab(String label, String value, Color themeColor) {
    final isSelected = _activeTab == value;
    if (isSelected) {
      return FilledButton(
        onPressed: () {},
        style: FilledButton.styleFrom(backgroundColor: themeColor),
        child: Text(label),
      );
    }
    return TextButton(
      onPressed: () => setState(() => _activeTab = value),
      child: Text(label),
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
