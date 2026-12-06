import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../services/local_db.dart';
import './goals.dart';
import './about.dart';
import './social/social_home.dart';
import '../discover/policies/policy_list.dart';
import './activate_sheet.dart';
import './terms.dart';
import './privacy.dart';
import './console/support/main_panel.dart';

class YouPage extends StatefulWidget {
  const YouPage({super.key});

  @override
  State<YouPage> createState() => _YouPageState();
}

class _YouPageState extends State<YouPage> {
  Future<void> _checkProfileAndNavigate(
    BuildContext context,
    String uid, {
    String tab = 'feed',
  }) async {
    // Show a quick loading indicator while checking RTDB
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(child: CircularProgressIndicator()),
    );

    try {
      final snap =
          await FirebaseFirestore.instance
              .collection('socialUsers')
              .doc(uid)
              .get();
      if (!context.mounted) return;
      Navigator.pop(context); // Remove loading indicator

      final userDoc =
          await FirebaseFirestore.instance.collection('users').doc(uid).get();
      final phone = userDoc.data()?['phoneNumber']?.toString() ?? '';

      bool incomplete = true;
      if (snap.exists) {
        final data = snap.data() ?? {};
        final username = data['username']?.toString() ?? '';
        if (username.trim().isNotEmpty && phone.trim().isNotEmpty) {
          incomplete = false;
        }
      }

      if (incomplete) {
        showDialog(
          context: context,
          builder:
              (context) => AlertDialog(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
                title: const Text('Complete your profile'),
                content: const Text(
                  'A username and phone number are required to interact with the community.',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Not now'),
                  ),
                  TextButton(
                    onPressed: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const AboutPage(),
                        ),
                      );
                    },
                    child: const Text('Set up now'),
                  ),
                ],
              ),
        );
      } else {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => SocialHomePage(initialTab: tab),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return const Center(child: Text('Please sign in.'));

    final isLight = Theme.of(context).brightness == Brightness.light;
    final themeColor = isLight ? Colors.teal[900]! : Colors.teal[100]!;

    return ValueListenableBuilder<int>(
      valueListenable: LocalDB.updateCounter,
      builder: (context, _, __) {
        return ListView(
          padding: const EdgeInsets.only(top: 20, bottom: 24),
          children: [
            // Medical Cover Card
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Card(
                elevation: 0,
                margin: EdgeInsets.zero,
                color: const Color(0xFFC62828),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      const Text(
                        'Your Medical Cover',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Buy a new cover or activate an existing one to view your benefits on the app.',
                        style: TextStyle(color: Colors.white, fontSize: 13),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 20),
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton(
                              onPressed: () => ActivateSheet.show(context),
                              style: FilledButton.styleFrom(
                                backgroundColor: Colors.white,
                                foregroundColor: const Color(0xFFC62828),
                              ),
                              child: const Text('Activate'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: FilledButton(
                              onPressed:
                                  () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder:
                                          (_) => const PolicyListPage(
                                            category: 'individual',
                                            title: 'Individual Policies',
                                          ),
                                    ),
                                  ),
                              style: FilledButton.styleFrom(
                                backgroundColor: Colors.white,
                                foregroundColor: const Color(0xFFC62828),
                              ),
                              child: const Text('Buy'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            // Community Carousel
            Padding(
              padding: const EdgeInsets.only(left: 44, right: 24),
              child: InkWell(
                onTap: () => _checkProfileAndNavigate(context, user.uid),
                child: Text(
                  'Community',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: themeColor,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 4),
            SizedBox(
              height: 170,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  _buildCommunityCard(
                    context,
                    'Friends',
                    'Your connections',
                    Symbols.people,
                    themeColor,
                    isLight,
                    user.uid,
                    'friends',
                  ),
                  _buildCommunityCard(
                    context,
                    'Groups',
                    'Your groups',
                    Symbols.groups,
                    themeColor,
                    isLight,
                    user.uid,
                    'groups',
                  ),
                  _buildCommunityCard(
                    context,
                    'Feed',
                    'Posts & updates',
                    Symbols.newspaper,
                    themeColor,
                    isLight,
                    user.uid,
                    'feed',
                  ),
                  _buildCommunityCard(
                    context,
                    'Challenges',
                    'Active challenges',
                    Symbols.emoji_events,
                    themeColor,
                    isLight,
                    user.uid,
                    'challenges',
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // Goals Carousel
            Padding(
              padding: const EdgeInsets.only(left: 44, right: 24),
              child: InkWell(
                onTap:
                    () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const GoalsPage(),
                      ),
                    ),
                child: Text(
                  'Goals',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: themeColor,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 4),
            SizedBox(
              height: 170,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  _buildGoalSummaryCard(
                    context,
                    'Activity',
                    '4 goals',
                    Symbols.steps,
                    themeColor,
                    isLight,
                    'activity',
                  ),
                  _buildGoalSummaryCard(
                    context,
                    'Nutrition',
                    '2 goals',
                    Symbols.grocery,
                    themeColor,
                    isLight,
                    'nutrition',
                  ),
                  _buildGoalSummaryCard(
                    context,
                    'Recovery',
                    '2 goals',
                    Symbols.bedtime,
                    themeColor,
                    isLight,
                    'recovery',
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // Your Info Carousel
            Padding(
              padding: const EdgeInsets.only(left: 44, right: 24),
              child: InkWell(
                onTap:
                    () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const AboutPage(),
                      ),
                    ),
                child: Text(
                  'Info',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: themeColor,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 4),
            SizedBox(
              height: 170,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  _buildInfoCard(
                    context,
                    'Profile',
                    ['Email', 'Phone'],
                    Symbols.person,
                    themeColor,
                    isLight,
                    'profile',
                  ),
                  _buildInfoCard(
                    context,
                    'Bio',
                    ['Birthday', 'Gender'],
                    Symbols.badge,
                    themeColor,
                    isLight,
                    'bio',
                  ),
                  _buildInfoCard(
                    context,
                    'Metrics',
                    ['Height', 'Weight'],
                    Symbols.scale,
                    themeColor,
                    isLight,
                    'metrics',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.only(left: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextButton(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed:
                        () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder:
                                (_) => const SupportMainPanel(initialTab: 0),
                          ),
                        ),
                    child: const Text('Get Support'),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed:
                        () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder:
                                (_) => const SupportMainPanel(
                                  initialTab: 1,
                                  autoOpenFeedbackSheet: true,
                                ),
                          ),
                        ),
                    child: const Text('Send Feedback'),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed:
                        () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const TermsPage()),
                        ),
                    child: const Text('Terms of Service'),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed:
                        () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const PrivacyPage(),
                          ),
                        ),
                    child: const Text('Privacy Policy'),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: () => FirebaseAuth.instance.signOut(),
                    child: const Text('Logout'),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildInfoCard(
    BuildContext context,
    String title,
    List<String> fields,
    IconData icon,
    Color themeColor,
    bool isLight,
    String section,
  ) {
    final cardColor = isLight ? Colors.grey[100] : Colors.grey[900];
    final fieldSummary = fields.join(' & ');
    return GestureDetector(
      onTap:
          () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => AboutPage(initSection: section),
            ),
          ),
      child: Container(
        width: 160,
        margin: const EdgeInsets.all(8),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: themeColor, size: 28),
            const SizedBox(height: 40),
            Text(
              title,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Text(
              fieldSummary,
              style: TextStyle(
                fontSize: 13,
                color: Colors.grey[600],
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGoalSummaryCard(
    BuildContext context,
    String title,
    String count,
    IconData icon,
    Color themeColor,
    bool isLight,
    String section,
  ) {
    final cardColor = isLight ? Colors.grey[100] : Colors.grey[900];
    return GestureDetector(
      onTap:
          () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => GoalsPage(initSection: section),
            ),
          ),
      child: Container(
        width: 160,
        margin: const EdgeInsets.all(8),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: themeColor, size: 28),
            const SizedBox(height: 40),
            Text(
              title,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Text(
              count,
              style: TextStyle(
                fontSize: 13,
                color: Colors.grey[600],
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCommunityCard(
    BuildContext context,
    String title,
    String subtitle,
    IconData icon,
    Color themeColor,
    bool isLight,
    String uid,
    String tab,
  ) {
    final cardColor = isLight ? Colors.grey[100] : Colors.grey[900];
    return GestureDetector(
      onTap: () => _checkProfileAndNavigate(context, uid, tab: tab),
      child: Container(
        width: 160,
        margin: const EdgeInsets.all(8),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: themeColor, size: 28),
            const SizedBox(height: 40),
            Text(
              title,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: TextStyle(
                fontSize: 13,
                color: Colors.grey[600],
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
