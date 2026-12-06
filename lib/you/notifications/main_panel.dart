import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../../services/theme_notifier.dart';
import 'messages_panel.dart';
import 'notification_panel.dart';

class MainPanelPage extends StatefulWidget {
  const MainPanelPage({super.key});

  @override
  State<MainPanelPage> createState() => _MainPanelPageState();
}

class _MainPanelPageState extends State<MainPanelPage> {
  int _tab = 0; // 0 = notifications, 1 = messages
  final String _uid = FirebaseAuth.instance.currentUser?.uid ?? '';

  Stream<int> get _unreadNotifStream => FirebaseFirestore.instance
      .collection('notifications')
      .doc(_uid)
      .collection('items')
      .where('read', isEqualTo: false)
      .snapshots()
      .map((qs) => qs.docs.length);

  Stream<int> get _unreadMsgStream => FirebaseFirestore.instance
      .collection('conversations')
      .doc(_uid)
      .collection('chats')
      .snapshots()
      .map(
        (qs) => qs.docs.fold<int>(
          0,
          (acc, d) => acc + ((d.data()['unreadCount'] as int?) ?? 0),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final themeColor = isLight ? Colors.teal[900]! : Colors.teal[100]!;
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
            padding: const EdgeInsets.only(top: 4, bottom: 8),
            child: Text(
              'Alerts',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.bold,
                color: themeColor,
              ),
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              StreamBuilder<int>(
                stream: _unreadNotifStream,
                builder: (context, snap) {
                  final count = snap.data ?? 0;
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child:
                        _tab == 0
                            ? FilledButton(
                              onPressed: () => setState(() => _tab = 0),
                              style: FilledButton.styleFrom(
                                backgroundColor: themeColor,
                              ),
                              child: Text(
                                count > 0
                                    ? 'Notifications ($count)'
                                    : 'Notifications',
                              ),
                            )
                            : TextButton(
                              onPressed: () => setState(() => _tab = 0),
                              child: Text(
                                count > 0
                                    ? 'Notifications ($count)'
                                    : 'Notifications',
                              ),
                            ),
                  );
                },
              ),
              StreamBuilder<int>(
                stream: _unreadMsgStream,
                builder: (context, snap) {
                  final count = snap.data ?? 0;
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child:
                        _tab == 1
                            ? FilledButton(
                              onPressed: () => setState(() => _tab = 1),
                              style: FilledButton.styleFrom(
                                backgroundColor: themeColor,
                              ),
                              child: Text(
                                count > 0 ? 'Messages ($count)' : 'Messages',
                              ),
                            )
                            : TextButton(
                              onPressed: () => setState(() => _tab = 1),
                              child: Text(
                                count > 0 ? 'Messages ($count)' : 'Messages',
                              ),
                            ),
                  );
                },
              ),
            ],
          ),
          Expanded(
            child: IndexedStack(
              index: _tab,
              children: const [NotificationPanel(), MessagesPanel()],
            ),
          ),
        ],
      ),
    );
  }
}
