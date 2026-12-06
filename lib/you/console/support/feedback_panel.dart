import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'feedback_details.dart';

class FeedbackPanel extends StatefulWidget {
  final String role;
  final bool forceForm;
  final bool autoOpenSheet;

  const FeedbackPanel({
    super.key,
    required this.role,
    this.forceForm = false,
    this.autoOpenSheet = false,
  });

  @override
  State<FeedbackPanel> createState() => _FeedbackPanelState();
}

class _FeedbackPanelState extends State<FeedbackPanel> {
  final _fs = FirebaseFirestore.instance;
  final String _uid = FirebaseAuth.instance.currentUser?.uid ?? '';

  @override
  void initState() {
    super.initState();
    if (widget.autoOpenSheet) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final isLight = Theme.of(context).brightness == Brightness.light;
        final themeColor = isLight ? Colors.teal[900]! : Colors.teal[100]!;
        _showFeedbackSheet(context, themeColor, isLight);
      });
    }
  }

  String _formatTime(int ms) {
    final dt = DateTime.fromMillisecondsSinceEpoch(ms);
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'just now';
    if (diff.inHours < 1) return '${diff.inMinutes}m ago';
    if (diff.inDays < 1) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return '${(diff.inDays / 7).floor()}w ago';
  }

  Future<void> _showFeedbackSheet(
    BuildContext context,
    Color themeColor,
    bool isLight,
  ) async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      isDismissible: true,
      enableDrag: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black26,
      builder:
          (ctx) => _FeedbackSheetBody(
            themeColor: themeColor,
            isLight: isLight,
            uid: _uid,
            onSuccess: () => Navigator.pop(ctx),
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final themeColor = isLight ? Colors.teal[900]! : Colors.teal[100]!;
    final isAdminOrSupport =
        !widget.forceForm &&
        (widget.role == 'admin' || widget.role == 'support');

    // Admin/support: see all feedback
    if (isAdminOrSupport) {
      return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream:
            _fs
                .collection('feedback')
                .orderBy('createdAt', descending: true)
                .snapshots(),
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return _FeedbackSkeleton(isLight: isLight, themeColor: themeColor);
          }
          final items = _parseItems(snap);
          if (items.isEmpty) {
            return _placeholder(
              Icons.feedback_outlined,
              'No feedback yet.',
              themeColor,
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            itemCount: items.length,
            itemBuilder:
                (_, i) => _FeedbackTile(
                  item: items[i],
                  themeColor: themeColor,
                  isLight: isLight,
                  formatTime: _formatTime,
                ),
          );
        },
      );
    }

    // Regular user: list their own feedback + FAB to add new
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream:
          _fs
              .collection('feedback')
              .where('fromUserId', isEqualTo: _uid)
              .orderBy('createdAt', descending: true)
              .snapshots(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return _FeedbackSkeleton(isLight: isLight, themeColor: themeColor);
        }
        final items = _parseItems(snap);

        return Stack(
          fit: StackFit.expand,
          children: [
            items.isEmpty
                ? _placeholder(
                  Icons.feedback_outlined,
                  'No feedback yet.\nTap + to share your thoughts.',
                  themeColor,
                )
                : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
                  itemCount: items.length,
                  itemBuilder:
                      (_, i) => _FeedbackTile(
                        item: items[i],
                        themeColor: themeColor,
                        isLight: isLight,
                        formatTime: _formatTime,
                      ),
                ),
            Positioned(
              bottom: 24,
              right: 24,
              child: FloatingActionButton(
                heroTag: 'new_feedback',
                backgroundColor: themeColor,
                foregroundColor: isLight ? Colors.white : Colors.black,
                elevation: 0,
                onPressed:
                    () => _showFeedbackSheet(context, themeColor, isLight),
                child: const Icon(Icons.edit),
              ),
            ),
          ],
        );
      },
    );
  }

  List<_FeedbackItem> _parseItems(
    AsyncSnapshot<QuerySnapshot<Map<String, dynamic>>> snap,
  ) {
    if (!snap.hasData || snap.data!.docs.isEmpty) return [];
    return snap.data!.docs
        .map((doc) {
          final m = doc.data();
          return _FeedbackItem(
            id: doc.id,
            fromUserId: m['fromUserId']?.toString() ?? '',
            message: m['message']?.toString() ?? '',
            createdAt: (m['createdAt'] as int?) ?? 0,
          );
        })
        .where((item) => item.message.isNotEmpty)
        .toList();
  }

  Widget _placeholder(IconData icon, String text, Color themeColor) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 64, color: Colors.grey[400]),
          const SizedBox(height: 16),
          Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w500,
              color: Colors.grey[500],
            ),
          ),
        ],
      ),
    );
  }
}

class _FeedbackSheetBody extends StatefulWidget {
  final Color themeColor;
  final bool isLight;
  final String uid;
  final VoidCallback onSuccess;

  const _FeedbackSheetBody({
    required this.themeColor,
    required this.isLight,
    required this.uid,
    required this.onSuccess,
  });

  @override
  State<_FeedbackSheetBody> createState() => _FeedbackSheetBodyState();
}

class _FeedbackSheetBodyState extends State<_FeedbackSheetBody> {
  final _controller = TextEditingController();
  bool _submitting = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final themeColor = widget.themeColor;
    final isLight = widget.isLight;
    return Padding(
      padding: EdgeInsets.only(
        left: 12,
        right: 12,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Container(
        decoration: BoxDecoration(
          color: isLight ? Colors.white : Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(28),
        ),
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey[400],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: Text(
                'Send Feedback',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: themeColor,
                ),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _controller,
              maxLines: 6,
              minLines: 4,
              autofocus: true,
              textAlignVertical: TextAlignVertical.top,
              decoration: InputDecoration(
                hintText: 'Share your thoughts',
                hintStyle: TextStyle(color: Colors.grey[600]),
                filled: true,
                fillColor: isLight ? Colors.grey[100] : Colors.grey[800],
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(20),
                  borderSide: BorderSide.none,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(20),
                  borderSide: BorderSide.none,
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(20),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.all(16),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: themeColor,
                  minimumSize: const Size.fromHeight(52),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                  ),
                ),
                onPressed:
                    _submitting
                        ? null
                        : () async {
                          final text = _controller.text.trim();
                          if (text.isEmpty) return;
                          setState(() => _submitting = true);
                          try {
                            await FirebaseFirestore.instance
                                .collection('feedback')
                                .add({
                                  'fromUserId': widget.uid,
                                  'message': text,
                                  'createdAt':
                                      DateTime.now().millisecondsSinceEpoch,
                                });
                            if (mounted) widget.onSuccess();
                          } catch (_) {
                            if (mounted) setState(() => _submitting = false);
                          }
                        },
                child:
                    _submitting
                        ? SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: isLight ? Colors.white : Colors.black,
                          ),
                        )
                        : const Text(
                          'Submit',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FeedbackItem {
  final String id;
  final String fromUserId;
  final String message;
  final int createdAt;

  const _FeedbackItem({
    required this.id,
    required this.fromUserId,
    required this.message,
    required this.createdAt,
  });
}

class _FeedbackTile extends StatefulWidget {
  final _FeedbackItem item;
  final Color themeColor;
  final bool isLight;
  final String Function(int) formatTime;

  const _FeedbackTile({
    required this.item,
    required this.themeColor,
    required this.isLight,
    required this.formatTime,
  });

  @override
  State<_FeedbackTile> createState() => _FeedbackTileState();
}

class _FeedbackTileState extends State<_FeedbackTile> {
  String _name = '';
  String _avatar = '';
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadUser();
  }

  Future<void> _loadUser() async {
    final uid = widget.item.fromUserId;
    if (uid.isEmpty) return;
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
    return ListTile(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      leading:
          _loading
              ? Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: Colors.grey.withOpacity(0.35),
                  shape: BoxShape.circle,
                ),
              )
              : CircleAvatar(
                radius: 22,
                backgroundColor: widget.themeColor,
                backgroundImage:
                    _avatar.isNotEmpty ? NetworkImage(_avatar) : null,
                child:
                    _avatar.isEmpty
                        ? Text(
                          _name.isNotEmpty ? _name[0].toUpperCase() : '?',
                          style: TextStyle(
                            color: textColor,
                            fontWeight: FontWeight.bold,
                          ),
                        )
                        : null,
              ),
      title: Text(
        _name.isEmpty ? widget.item.fromUserId : _name,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        widget.item.message,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: Colors.grey[500]),
      ),
      trailing: Text(
        widget.item.createdAt > 0
            ? widget.formatTime(widget.item.createdAt)
            : '',
        style: TextStyle(fontSize: 11, color: Colors.grey[400]),
      ),
      onTap:
          () => Navigator.push(
            context,
            MaterialPageRoute(
              builder:
                  (_) => FeedbackDetailsPage(
                    feedbackId: widget.item.id,
                    fromUserId: widget.item.fromUserId,
                    fromName: _name,
                    fromAvatar: _avatar,
                    message: widget.item.message,
                    createdAt: widget.item.createdAt,
                  ),
            ),
          ),
    );
  }
}

class _FeedbackSkeleton extends StatefulWidget {
  final Color themeColor;
  final bool isLight;
  const _FeedbackSkeleton({required this.themeColor, required this.isLight});

  @override
  State<_FeedbackSkeleton> createState() => _FeedbackSkeletonState();
}

class _FeedbackSkeletonState extends State<_FeedbackSkeleton>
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
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              itemCount: 7,
              itemBuilder:
                  (_, __) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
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
                              _box(110, 14, c),
                              const SizedBox(height: 6),
                              _box(double.infinity, 12, c),
                              const SizedBox(height: 4),
                              _box(160, 12, c),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        _box(30, 11, c, radius: 4),
                      ],
                    ),
                  ),
            ),
          ),
    );
  }
}
