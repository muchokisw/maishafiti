import 'package:flutter/material.dart';
import '../services/theme_notifier.dart';

class TermsPage extends StatelessWidget {
  const TermsPage({super.key});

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
            'Terms of Service',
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
            title: '1. Acceptance of Terms',
            body:
                'By downloading, installing, or using MaishaFiti ("the App"), you agree to be bound by these Terms of Service. If you do not agree to these terms, please do not use the App.',
          ),
          _Section(
            cardColor: cardColor,
            textColor: textColor,
            subColor: subColor,
            themeColor: themeColor,
            title: '2. Description of Service',
            body:
                'MaishaFiti is a personal health and fitness tracking application that collects, analyses, and displays your activity data including steps, calories burned, distance travelled, active minutes, sleep, and other health metrics. The App integrates with third-party health platforms such as Google Fit, Fitbit, Health Connect (Android), and Apple Health (iOS) to provide a unified view of your wellness.',
          ),
          _Section(
            cardColor: cardColor,
            textColor: textColor,
            subColor: subColor,
            themeColor: themeColor,
            title: '3. Eligibility',
            body:
                'You must be at least 13 years of age to use MaishaFiti. If you are under 18, you must have the consent of a parent or legal guardian. By using the App you represent that you meet these requirements.',
          ),
          _Section(
            cardColor: cardColor,
            textColor: textColor,
            subColor: subColor,
            themeColor: themeColor,
            title: '4. Health Disclaimer',
            body:
                'MaishaFiti is designed for general wellness and informational purposes only. It is not a medical device and is not intended to diagnose, treat, cure, or prevent any medical condition. Always consult a qualified healthcare professional before making decisions about your health, diet, or exercise routine. Do not disregard professional medical advice based on information provided by the App.',
          ),
          _Section(
            cardColor: cardColor,
            textColor: textColor,
            subColor: subColor,
            themeColor: themeColor,
            title: '5. User Accounts',
            body:
                'You are responsible for maintaining the confidentiality of your account credentials and for all activity that occurs under your account. You agree to notify us immediately if you suspect any unauthorised access to your account. We reserve the right to suspend or terminate accounts that violate these Terms.',
          ),
          _Section(
            cardColor: cardColor,
            textColor: textColor,
            subColor: subColor,
            themeColor: themeColor,
            title: '6. Acceptable Use',
            body:
                'You agree not to:\n• Use the App for any unlawful purpose.\n• Attempt to reverse-engineer, decompile, or tamper with any part of the App.\n• Upload or transmit harmful, offensive, or misleading content.\n• Use the App to impersonate another person.\n• Interfere with the App\'s infrastructure or security mechanisms.',
          ),
          _Section(
            cardColor: cardColor,
            textColor: textColor,
            subColor: subColor,
            themeColor: themeColor,
            title: '7. Third-Party Integrations',
            body:
                'The App connects to Google Fit, Fitbit (via Google Fit sync), Health Connect, and Apple Health. Your use of these platforms is governed by their respective terms of service and privacy policies. MaishaFiti is not responsible for data practices of third-party services.',
          ),
          _Section(
            cardColor: cardColor,
            textColor: textColor,
            subColor: subColor,
            themeColor: themeColor,
            title: '8. Intellectual Property',
            body:
                'All content, branding, and software within MaishaFiti are the intellectual property of the MaishaFiti team or its licensors. You may not copy, distribute, or create derivative works without explicit written permission.',
          ),
          _Section(
            cardColor: cardColor,
            textColor: textColor,
            subColor: subColor,
            themeColor: themeColor,
            title: '9. Limitation of Liability',
            body:
                'To the maximum extent permitted by applicable law, MaishaFiti and its developers shall not be liable for any indirect, incidental, special, or consequential damages arising from your use of or inability to use the App, including loss of data or health-related decisions made based on App information.',
          ),
          _Section(
            cardColor: cardColor,
            textColor: textColor,
            subColor: subColor,
            themeColor: themeColor,
            title: '10. Changes to Terms',
            body:
                'We may update these Terms of Service from time to time. Continued use of the App after changes are posted constitutes your acceptance of the revised terms. We will indicate the date of the last update at the top of this page.',
          ),
          _Section(
            cardColor: cardColor,
            textColor: textColor,
            subColor: subColor,
            themeColor: themeColor,
            title: '11. Governing Law',
            body:
                'These Terms shall be governed by and construed in accordance with the laws of the jurisdiction in which MaishaFiti operates, without regard to its conflict of law provisions.',
          ),
          _Section(
            cardColor: cardColor,
            textColor: textColor,
            subColor: subColor,
            themeColor: themeColor,
            title: '12. Contact',
            body:
                'If you have any questions about these Terms of Service, please reach out to us via the "Get Support" option in the app.',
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
