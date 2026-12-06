import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../../services/theme_notifier.dart';
import 'feed/create_post.dart';
import 'feed/feed.dart';
import 'friends/friends.dart';
import 'groups/groups.dart';
import 'groups/create_group.dart';
import 'challenges/challenges.dart';
import 'challenges/create_challenge.dart';
import 'profile/user_profile.dart';

class SocialHomePage extends StatefulWidget {
  final String initialTab;
  const SocialHomePage({super.key, this.initialTab = 'feed'});

  @override
  State<SocialHomePage> createState() => _SocialHomePageState();
}

class _SocialHomePageState extends State<SocialHomePage> {
  late String _activeTab;

  @override
  void initState() {
    super.initState();
    _activeTab = widget.initialTab;
  }

  int _feedRefreshTick = 0;
  final GlobalKey<GroupsPageState> _groupsKey = GlobalKey();
  final GlobalKey<FriendsPageState> _friendsKey = GlobalKey();
  final GlobalKey<ChallengesPageState> _challengesKey = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final themeColor = isLight ? Colors.teal[900] : Colors.teal[100];
    final cardColor = isLight ? Colors.grey[100] : Theme.of(context).cardColor;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios, color: themeColor!),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: null,
        centerTitle: true,
        toolbarHeight: 84,
        actions: [
          IconButton(
            tooltip: 'My profile',
            icon: Icon(Icons.person, color: themeColor),
            onPressed: () {
              final uid = FirebaseAuth.instance.currentUser?.uid;
              if (uid != null) {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => UserProfilePage(userId: uid),
                  ),
                );
              }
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
      body: Column(
        children: [
          //const SizedBox(height: 24),
          Center(
            child: Text(
              const {
                    'feed': 'Feed',
                    'friends': 'Friends',
                    'groups': 'Groups',
                    'challenges': 'Challenges',
                  }[_activeTab] ??
                  'Community',
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: themeColor,
              ),
            ),
          ),
          const SizedBox(height: 24),
          Expanded(
            child: Stack(
              children: [
                // Page content
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  child: _buildPage(_activeTab),
                ),

                // FAB above nav bar (feed or groups only)
                if (_activeTab != 'friends')
                  Positioned(
                    bottom: 24 + 72 + 16,
                    right: 24,
                    child: FloatingActionButton(
                      onPressed: () async {
                        if (_activeTab == 'feed') {
                          final posted = await Navigator.push<bool>(
                            context,
                            MaterialPageRoute(
                              builder: (context) => const CreatePostPage(),
                            ),
                          );
                          if (posted == true && mounted) {
                            setState(() {
                              _feedRefreshTick++;
                            });
                          }
                        } else if (_activeTab == 'groups') {
                          final created = await Navigator.push<bool>(
                            context,
                            MaterialPageRoute(
                              builder: (context) => const CreateGroupPage(),
                            ),
                          );
                          if (created == true && mounted) {
                            _groupsKey.currentState?.setState(() {});
                          }
                        } else if (_activeTab == 'challenges') {
                          final created = await Navigator.push<bool>(
                            context,
                            MaterialPageRoute(
                              builder: (context) => const CreateChallengePage(),
                            ),
                          );
                          if (created == true && mounted) {
                            _challengesKey.currentState?.setState(() {});
                          }
                        }
                      },
                      backgroundColor: themeColor,
                      foregroundColor: isLight ? Colors.white : Colors.black,
                      elevation: 0,
                      child: Icon(
                        _activeTab == 'feed'
                            ? Symbols.edit_note
                            : _activeTab == 'challenges'
                            ? Symbols.add_2
                            : Symbols.group_add,
                      ),
                    ),
                  ),

                // Floating nav bar
                Positioned(
                  bottom: 24,
                  left: 24,
                  right: 24,
                  child: Container(
                    height: 84,
                    decoration: BoxDecoration(
                      color: cardColor,
                      borderRadius: BorderRadius.circular(36),
                      // boxShadow: [
                      //   BoxShadow(
                      //     color: Colors.black.withOpacity(0.08),
                      //     blurRadius: 16,
                      //     offset: const Offset(0, 4),
                      //   ),
                      // ],
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _navItem(
                          'feed',
                          Symbols.dynamic_feed,
                          themeColor,
                          isLight,
                        ),
                        _navItem('friends', Symbols.group, themeColor, isLight),
                        _navItem('groups', Symbols.groups, themeColor, isLight),
                        _navItem(
                          'challenges',
                          Symbols.emoji_events,
                          themeColor,
                          isLight,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _navItem(String tab, IconData icon, Color? themeColor, bool isLight) {
    final isSelected = _activeTab == tab;
    final pillColor = isLight ? Colors.teal[900]! : Colors.teal[100]!;
    final iconOnPill = isLight ? Colors.white : Colors.black;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _activeTab = tab),
        borderRadius: BorderRadius.circular(32),
        child: SizedBox(
          height: 84,
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              decoration: BoxDecoration(
                color: isSelected ? pillColor : Colors.transparent,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Icon(
                icon,
                color: isSelected ? iconOnPill : themeColor,
                size: 24,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPage(String tab) {
    switch (tab) {
      case 'feed':
        return FeedPage(
          key: ValueKey('feed_$_feedRefreshTick'),
          onAddFriends: () => setState(() => _activeTab = 'friends'),
          onJoinGroup: () => setState(() => _activeTab = 'groups'),
        );
      case 'friends':
        return FriendsPage(key: _friendsKey);
      case 'groups':
        return GroupsPage(key: _groupsKey);
      case 'challenges':
        return ChallengesPage(key: _challengesKey);
      default:
        return const SizedBox.shrink();
    }
  }
}
