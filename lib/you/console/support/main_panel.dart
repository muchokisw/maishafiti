import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../../../services/theme_notifier.dart';
import 'feedback_panel.dart';
import 'support_panel.dart';

class SupportMainPanel extends StatefulWidget {
  final bool embedded;
  final int initialTab;
  final bool autoOpenFeedbackSheet;

  const SupportMainPanel({
    super.key,
    this.embedded = false,
    this.initialTab = 0,
    this.autoOpenFeedbackSheet = false,
  });

  @override
  State<SupportMainPanel> createState() => _SupportMainPanelState();
}

class _SupportMainPanelState extends State<SupportMainPanel> {
  late int _tab;
  final String _uid = FirebaseAuth.instance.currentUser?.uid ?? '';
  String _role = 'user';
  bool _roleLoaded = false;

  @override
  void initState() {
    super.initState();
    _tab = widget.initialTab;
    _loadRole();
  }

  Future<void> _loadRole() async {
    final snap =
        await FirebaseFirestore.instance.collection('users').doc(_uid).get();
    final role =
        snap.exists ? (snap.data()?['role']?.toString() ?? 'user') : 'user';
    if (mounted)
      setState(() {
        _role = role;
        _roleLoaded = true;
      });
  }

  Stream<int> get _unreadSupportStream => FirebaseFirestore.instance
      .collection('supportConversations')
      .doc(_uid)
      .collection('chats')
      .snapshots()
      .map((snap) {
        return snap.docs.fold<int>(
          0,
          (acc, doc) => acc + ((doc.data()['unreadCount'] as int?) ?? 0),
        );
      });

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final themeColor = isLight ? Colors.teal[900]! : Colors.teal[100]!;

    return Scaffold(
      appBar:
          widget.embedded
              ? null
              : AppBar(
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
              'Help Center',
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
                stream: _unreadSupportStream,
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
                                count > 0 ? 'Support ($count)' : 'Support',
                              ),
                            )
                            : TextButton(
                              onPressed: () => setState(() => _tab = 0),
                              child: Text(
                                count > 0 ? 'Support ($count)' : 'Support',
                              ),
                            ),
                  );
                },
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child:
                    _tab == 1
                        ? FilledButton(
                          onPressed: () => setState(() => _tab = 1),
                          style: FilledButton.styleFrom(
                            backgroundColor: themeColor,
                          ),
                          child: const Text('Feedback'),
                        )
                        : TextButton(
                          onPressed: () => setState(() => _tab = 1),
                          child: const Text('Feedback'),
                        ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Expanded(
            child:
                !_roleLoaded
                    ? Center(
                      child: CircularProgressIndicator(color: themeColor),
                    )
                    : AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      child:
                          _tab == 0
                              ? SupportPanel(
                                key: const ValueKey('support'),
                                role: _role,
                              )
                              : FeedbackPanel(
                                key: const ValueKey('feedback'),
                                role: _role,
                                forceForm: !widget.embedded,
                                autoOpenSheet: widget.autoOpenFeedbackSheet,
                              ),
                    ),
          ),
        ],
      ),
    );
  }
}
