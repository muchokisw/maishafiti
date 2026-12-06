import 'package:flutter/material.dart';
import '../services/theme_notifier.dart';

class PrivacyPage extends StatelessWidget {
  const PrivacyPage({super.key});

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final themeColor = isLight ? Colors.teal[900]! : Colors.teal[100]!;
    final cardColor = isLight ? Colors.grey[100]! : Colors.grey[900]!;
    final textColor = isLight ? Colors.grey[900]! : Colors.grey[100]!;
    final subColor = isLight ? Colors.black87 : Colors.white70;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios, color: themeColor),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: null,
        toolbarHeight: 72,
        backgroundColor: Colors.transparent,
        elevation: 0,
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
                  onPressed: () => ThemeNotifier.toggleTheme(),
                ),
          ),
          const SizedBox(width: 16),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
        children: [
          Text(
            'Privacy Policy',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.bold,
              color: themeColor,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Last updated: May 2026',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: subColor),
          ),
          const SizedBox(height: 20),
          _Section(
            cardColor: cardColor,
            textColor: textColor,
            subColor: subColor,
            themeColor: themeColor,
            title: '1. Overview',
            body:
                'MaishaFiti ("we", "our", or "the App") is committed to protecting your personal information. This Privacy Policy explains what data we collect, how we use it, and your rights regarding your information. By using MaishaFiti you agree to the practices described here.',
          ),
          _Section(
            cardColor: cardColor,
            textColor: textColor,
            subColor: subColor,
            themeColor: themeColor,
            title: '2. Data We Collect',
            body:
                'We collect the following categories of data:\n\n• Account Information — display name, profile photo URL, and email address provided during sign-up.\n• Health & Activity Data — steps, calories burned, distance travelled, active minutes, sleep, heart rate, and workouts synced from Health Connect, Apple Health, or Google Fit.\n• Device Information — device type, operating system version, and app version for diagnostics.\n• Usage Data — in-app interactions, goals set, and feature usage to improve the App.\n• Location Data — coarse location when using map-based features (e.g., route tracking). You may deny location access in system settings.',
          ),
          _Section(
            cardColor: cardColor,
            textColor: textColor,
            subColor: subColor,
            themeColor: themeColor,
            title: '3. How We Use Your Data',
            body:
                'Your data is used to:\n\n• Display your health metrics, trends, and goal progress within the App.\n• Sync activity data with connected devices and platforms (Google Fit, Health Connect, Apple Health).\n• Power the AI wellness assistant feature using anonymised query context.\n• Send in-app notifications and alerts relevant to your health goals.\n• Improve the App through aggregated, anonymised analytics.\n\nWe do not sell your personal data to third parties.',
          ),
          _Section(
            cardColor: cardColor,
            textColor: textColor,
            subColor: subColor,
            themeColor: themeColor,
            title: '4. Data Storage & Security',
            body:
                'Your data is stored in Firebase Realtime Database and Firebase Storage, both provided by Google. Data in transit is encrypted via HTTPS/TLS. Sensitive credentials (such as connected device tokens) are stored using platform-level encrypted storage (flutter_secure_storage). We implement reasonable technical and organisational measures to protect your data, but no system is completely secure.',
          ),
          _Section(
            cardColor: cardColor,
            textColor: textColor,
            subColor: subColor,
            themeColor: themeColor,
            title: '5. Third-Party Services',
            body:
                'MaishaFiti integrates with the following third-party services, each with their own privacy policies:\n\n• Google Firebase (database, authentication, storage)\n• Google Fit REST API (fitness data aggregation)\n• Google Sign-In (OAuth2 authentication)\n• Health Connect — Android platform health data hub\n• Apple HealthKit — iOS platform health data hub\n\nWe encourage you to review the privacy policies of these services.',
          ),
          _Section(
            cardColor: cardColor,
            textColor: textColor,
            subColor: subColor,
            themeColor: themeColor,
            title: '6. AI Chat Feature',
            body:
                'The AI wellness assistant uses Google\'s Gemini API. When you send a message, the text of your query is transmitted to Google\'s servers to generate a response. Conversations are stored in your account\'s Firebase database so you can access your chat history. Do not share sensitive personal or medical information in the chat that you would not want processed by an AI model.',
          ),
          _Section(
            cardColor: cardColor,
            textColor: textColor,
            subColor: subColor,
            themeColor: themeColor,
            title: '7. Data Sharing & Disclosure',
            body:
                'We do not sell or rent your personal data. We may share data in the following limited circumstances:\n\n• With service providers who help us operate the App (e.g., Firebase), under strict data processing agreements.\n• If required by law, regulation, or valid legal process.\n• To protect the rights, property, or safety of MaishaFiti, our users, or the public.',
          ),
          _Section(
            cardColor: cardColor,
            textColor: textColor,
            subColor: subColor,
            themeColor: themeColor,
            title: '8. Your Rights',
            body:
                'You have the right to:\n\n• Access the personal data we hold about you.\n• Request correction of inaccurate data.\n• Request deletion of your account and associated data.\n• Withdraw consent for health data collection at any time by disconnecting integrations in the Devices & Apps section.\n• Export your data (contact support for data export requests).\n\nTo exercise these rights, use the "Get Support" option in the App.',
          ),
          _Section(
            cardColor: cardColor,
            textColor: textColor,
            subColor: subColor,
            themeColor: themeColor,
            title: '9. Children\'s Privacy',
            body:
                'MaishaFiti is not directed at children under the age of 13. We do not knowingly collect personal information from children under 13. If you believe a child has provided us with personal data, please contact us and we will delete it promptly.',
          ),
          _Section(
            cardColor: cardColor,
            textColor: textColor,
            subColor: subColor,
            themeColor: themeColor,
            title: '10. Data Retention',
            body:
                'We retain your data for as long as your account is active. If you delete your account, your personal data and health records will be permanently removed from our servers within 30 days, except where retention is required by law.',
          ),
          _Section(
            cardColor: cardColor,
            textColor: textColor,
            subColor: subColor,
            themeColor: themeColor,
            title: '11. Changes to This Policy',
            body:
                'We may update this Privacy Policy periodically. We will notify you of significant changes via an in-app notification. The "Last updated" date at the top of this page reflects the most recent revision.',
          ),
          _Section(
            cardColor: cardColor,
            textColor: textColor,
            subColor: subColor,
            themeColor: themeColor,
            title: '12. Contact Us',
            body:
                'If you have questions or concerns about this Privacy Policy or your data, please contact us via the "Get Support" option in the App. We aim to respond to all requests within 7 business days.',
          ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  final Color cardColor;
  final Color textColor;
  final Color subColor;
  final Color themeColor;
  final String title;
  final String body;

  const _Section({
    required this.cardColor,
    required this.textColor,
    required this.subColor,
    required this.themeColor,
    required this.title,
    required this.body,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: themeColor,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              body,
              style: TextStyle(fontSize: 14, color: subColor, height: 1.6),
            ),
          ],
        ),
      ),
    );
  }
}
