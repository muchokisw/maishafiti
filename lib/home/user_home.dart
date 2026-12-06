import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../services/local_db.dart';
import '../you/console/console.dart';
import '../you/notifications/main_panel.dart';
import 'package:maishafiti/discover/discover_page.dart';
import 'package:maishafiti/home/home_page.dart';
import '../services/theme_notifier.dart';
import 'package:maishafiti/you/you_page.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'devices/devices_page.dart';

class UserHome extends StatefulWidget {
  const UserHome({super.key});

  static final ValueNotifier<int> currentTabIndex = ValueNotifier(0);
  static bool justSignedIn = false;

  @override
  State<UserHome> createState() => _UserHomeState();
}

class _UserHomeState extends State<UserHome> {
  int _currentIndex = 0;
  bool _isAdmin = false;

  @override
  void initState() {
    super.initState();
    _checkAdminStatus();
  }

  Future<void> _checkAdminStatus() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        final details = await LocalDB.instance.getUserDetails(user.uid);
        if (mounted) {
          setState(() {
            _isAdmin =
                details['role'] == 'admin' || details['role'] == 'support';
          });
        }
      }
    } catch (_) {
      // Non-critical — admin status defaults to false on error.
    }
  }

  static const List<Widget> _pages = <Widget>[
    HomePage(),
    DiscoverPage(),
    YouPage(),
  ];

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;

    return Scaffold(
      appBar:
          _currentIndex != 1
              ? AppBar(
                elevation: 0,
                backgroundColor: Colors.transparent,
                centerTitle: false,
                title:
                    (_currentIndex == 0 || _currentIndex == 2)
                        ? Text(
                          'MaishaFiti',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color:
                                isLight ? Colors.teal[900] : Colors.teal[100],
                          ),
                        )
                        : null,
                actions: [
                  if (_currentIndex == 2) _NotifBadgeButton(isLight: isLight),
                  if (_currentIndex == 2 && _isAdmin)
                    ValueListenableBuilder<ThemeMode>(
                      valueListenable: ThemeNotifier.themeMode,
                      builder: (context, mode, _) {
                        final currentIsLight =
                            mode == ThemeMode.light ||
                            (mode == ThemeMode.system &&
                                MediaQuery.of(context).platformBrightness ==
                                    Brightness.light);
                        final Color themeColor =
                            currentIsLight
                                ? Colors.teal[900]!
                                : Colors.teal[100]!;
                        return IconButton(
                          icon: Icon(Icons.dashboard, color: themeColor),
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => const ConsolePage(),
                              ),
                            );
                          },
                        );
                      },
                    ),
                  if (_currentIndex == 0)
                    IconButton(
                      tooltip: 'Sync devices',
                      icon: Icon(
                        Icons.devices_other_sharp,
                        color: isLight ? Colors.teal[900] : Colors.teal[100],
                      ),
                      onPressed:
                          () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => const DevicesPage(),
                            ),
                          ),
                    ),
                  if (_currentIndex != 1)
                    ValueListenableBuilder<ThemeMode>(
                      valueListenable: ThemeNotifier.themeMode,
                      builder: (context, mode, _) {
                        final currentIsLight =
                            mode == ThemeMode.light ||
                            (mode == ThemeMode.system &&
                                MediaQuery.of(context).platformBrightness ==
                                    Brightness.light);
                        final Color actionColor =
                            currentIsLight
                                ? Colors.teal[900]!
                                : Colors.teal[100]!;
                        return IconButton(
                          icon: Icon(
                            currentIsLight
                                ? Icons.brightness_4
                                : Icons.brightness_6,
                            color: actionColor,
                          ),
                          onPressed: () => ThemeNotifier.toggleTheme(),
                        );
                      },
                    ),
                  const SizedBox(width: 16),
                ],
              )
              : null,
      body: IndexedStack(index: _currentIndex, children: _pages),
      bottomNavigationBar: Theme(
        data: Theme.of(context).copyWith(
          navigationBarTheme: NavigationBarThemeData(
            labelTextStyle: WidgetStateProperty.resolveWith((states) {
              final selected = states.contains(WidgetState.selected);
              return TextStyle(
                color:
                    selected
                        ? (isLight ? Colors.teal[900] : Colors.teal[100])
                        : Colors.grey,
                fontSize: 14,
                fontWeight: FontWeight.bold,
              );
            }),
          ),
        ),
        child: NavigationBar(
          selectedIndex: _currentIndex,
          onDestinationSelected: (index) {
            setState(() {
              _currentIndex = index;
              UserHome.currentTabIndex.value = index;
            });
          },
          backgroundColor: isLight ? Colors.grey[100] : Colors.grey[900],
          indicatorColor: Colors.teal.withValues(alpha: 0.2),
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          height: 80,
          surfaceTintColor: Colors.transparent,
          destinations: [
            NavigationDestination(
              icon: Icon(
                Symbols.trip_origin,
                color:
                    _currentIndex == 0
                        ? (isLight ? Colors.teal[900] : Colors.teal[100])
                        : Colors.grey,
              ),
              label: 'Home',
            ),
            NavigationDestination(
              icon: Icon(
                Icons.auto_awesome,
                color:
                    _currentIndex == 1
                        ? (isLight ? Colors.teal[900] : Colors.teal[100])
                        : Colors.grey,
              ),
              label: 'Discover',
            ),
            NavigationDestination(
              icon: Icon(
                Icons.person,
                color:
                    _currentIndex == 2
                        ? (isLight ? Colors.teal[900] : Colors.teal[100])
                        : Colors.grey,
              ),
              label: 'You',
            ),
          ],
        ),
      ),
    );
  }
}

class _NotifBadgeButton extends StatelessWidget {
  final bool isLight;
  const _NotifBadgeButton({required this.isLight});

  Stream<int> _totalUnreadStream(String uid) {
    final notifStream = FirebaseFirestore.instance
        .collection('notifications')
        .doc(uid)
        .collection('items')
        .where('read', isEqualTo: false)
        .snapshots()
        .map((qs) => qs.docs.length);
    final msgStream = FirebaseFirestore.instance
        .collection('conversations')
        .doc(uid)
        .collection('chats')
        .snapshots()
        .map(
          (qs) => qs.docs.fold<int>(
            0,
            (s, d) => s + ((d.data()['unreadCount'] as int?) ?? 0),
          ),
        );
    return notifStream.asyncExpand((n) => msgStream.map((m) => n + m));
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    final themeColor = isLight ? Colors.teal[900]! : Colors.teal[100]!;

    if (uid.isEmpty) {
      return IconButton(
        icon: Icon(Icons.chat_bubble, color: themeColor),
        onPressed:
            () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const MainPanelPage()),
            ),
      );
    }

    return StreamBuilder<int>(
      stream: _totalUnreadStream(uid),
      builder: (context, snap) {
        final count = snap.data ?? 0;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            IconButton(
              icon: Icon(
                count > 0 ? Icons.chat_bubble : Icons.chat_bubble,
                color: themeColor,
              ),
              onPressed:
                  () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const MainPanelPage()),
                  ),
            ),
            if (count > 0)
              Positioned(
                right: 4,
                top: 4,
                child: IgnorePointer(
                  child: Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: Colors.red,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isLight ? Colors.white : Colors.black,
                        width: 1.5,
                      ),
                    ),
                    constraints: const BoxConstraints(
                      minWidth: 16,
                      minHeight: 16,
                    ),
                    child: Text(
                      count > 99 ? '99+' : '$count',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
