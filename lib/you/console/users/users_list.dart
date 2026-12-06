import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'user_details.dart';

class UsersListPage extends StatefulWidget {
  const UsersListPage({super.key});

  @override
  State<UsersListPage> createState() => _UsersListPageState();
}

class _UsersListPageState extends State<UsersListPage> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';

  List<Map<String, dynamic>> _allUsers = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadUsers();
    _searchCtrl.addListener(() {
      setState(() => _query = _searchCtrl.text.trim().toLowerCase());
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadUsers() async {
    final snap = await FirebaseFirestore.instance.collection('users').get();
    if (snap.docs.isEmpty) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    final list =
        snap.docs
            .map((d) {
              final m = Map<String, dynamic>.from(d.data());
              m['userId'] = d.id;
              return m;
            })
            .where(
              (u) =>
                  (u['displayName'] ?? '').toString().trim().isNotEmpty ||
                  (u['email'] ?? '').toString().trim().isNotEmpty,
            )
            .toList();
    list.sort((a, b) {
      final na = (a['displayName'] ?? '').toString().toLowerCase();
      final nb = (b['displayName'] ?? '').toString().toLowerCase();
      return na.compareTo(nb);
    });
    if (mounted)
      setState(() {
        _allUsers = list;
        _loading = false;
      });
  }

  List<Map<String, dynamic>> get _filtered {
    if (_query.isEmpty) return _allUsers;
    return _allUsers.where((u) {
      final name = (u['displayName'] ?? '').toString().toLowerCase();
      final email = (u['email'] ?? '').toString().toLowerCase();
      final phone = (u['phoneNumber'] ?? '').toString().toLowerCase();
      return name.contains(_query) ||
          email.contains(_query) ||
          phone.contains(_query);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final themeColor = isLight ? Colors.teal[900]! : Colors.teal[100]!;
    final cardColor = isLight ? Colors.grey[100]! : Theme.of(context).cardColor;
    final filtered = _filtered;

    return Scaffold(
      body: Column(
        children: [
          // Title with count
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 4),
            child: Center(
              child: Text(
                _loading
                    ? 'Users'
                    : _query.isEmpty
                    ? '${_allUsers.length} Users'
                    : '${filtered.length} of ${_allUsers.length} Users',
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: themeColor,
                ),
              ),
            ),
          ),

          // Search bar
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            child: TextField(
              controller: _searchCtrl,
              decoration: InputDecoration(
                prefixIcon: Icon(Icons.search, color: themeColor),
                suffixIcon:
                    _query.isNotEmpty
                        ? IconButton(
                          icon: const Icon(Icons.clear),
                          onPressed: () => _searchCtrl.clear(),
                        )
                        : null,
                filled: true,
                fillColor: cardColor,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 14,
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
                    color: themeColor.withOpacity(0.4),
                    width: 1.5,
                  ),
                ),
              ),
            ),
          ),

          // List
          Expanded(
            child:
                _loading
                    ? _UsersSkeleton(isLight: isLight)
                    : filtered.isEmpty
                    ? Center(
                      child: Text(
                        'No users found',
                        style: TextStyle(color: Colors.grey[500]),
                      ),
                    )
                    : RefreshIndicator(
                      onRefresh: _loadUsers,
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
                        itemCount: filtered.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 2),
                        itemBuilder: (context, i) {
                          final u = filtered[i];
                          final name =
                              (u['displayName'] ?? 'Unknown').toString();
                          final email = (u['email'] ?? '').toString();
                          final photo = (u['profilePicUrl'] ?? '').toString();
                          final initial =
                              name.isNotEmpty ? name[0].toUpperCase() : '?';
                          final isActive = u['isActive'] != false;
                          final dotColor = isActive ? themeColor : Colors.grey;

                          return ListTile(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            leading: CircleAvatar(
                              radius: 22,
                              backgroundColor: themeColor,
                              backgroundImage:
                                  photo.isNotEmpty ? NetworkImage(photo) : null,
                              child:
                                  photo.isEmpty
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
                            title: Text(
                              name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 15,
                              ),
                            ),
                            subtitle:
                                email.isNotEmpty
                                    ? Text(
                                      email,
                                      style: TextStyle(
                                        fontSize: 13,
                                        color:
                                            isLight
                                                ? Colors.black45
                                                : Colors.white54,
                                      ),
                                    )
                                    : null,
                            trailing: Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                color: dotColor,
                                shape: BoxShape.circle,
                              ),
                            ),
                            onTap:
                                () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder:
                                        (_) => UserDetailsPage(
                                          userId: u['userId'],
                                        ),
                                  ),
                                ),
                          );
                        },
                      ),
                    ),
          ),
        ],
      ), // Column
    ); // Scaffold
  }
}

// ─── Skeleton ─────────────────────────────────────────────────────────────────

class _UsersSkeleton extends StatefulWidget {
  final bool isLight;
  const _UsersSkeleton({required this.isLight});
  @override
  State<_UsersSkeleton> createState() => _UsersSkeletonState();
}

class _UsersSkeletonState extends State<_UsersSkeleton>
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
          itemCount: 10,
          itemBuilder:
              (_, __) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
                child: Row(
                  children: [
                    _box(44, 44, c, r: 22),
                    const SizedBox(width: 16),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _box(130, 13, c),
                        const SizedBox(height: 5),
                        _box(80, 11, c),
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
