import 'package:flutter/material.dart';
import '../../../services/theme_notifier.dart';

class FeedbackDetailsPage extends StatelessWidget {
  final String feedbackId;
  final String fromUserId;
  final String fromName;
  final String fromAvatar;
  final String message;
  final int createdAt;

  const FeedbackDetailsPage({
    super.key,
    required this.feedbackId,
    required this.fromUserId,
    required this.fromName,
    required this.fromAvatar,
    required this.message,
    required this.createdAt,
  });

  String _formatDate(int ms) {
    final dt = DateTime.fromMillisecondsSinceEpoch(ms);
    return '${dt.year}-${dt.month.toString().padLeft(2, '0')}-'
        '${dt.day.toString().padLeft(2, '0')}  '
        '${dt.hour.toString().padLeft(2, '0')}:'
        '${dt.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final themeColor = isLight ? Colors.teal[900]! : Colors.teal[100]!;
    final textOnTheme = isLight ? Colors.white : Colors.black;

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
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: CircleAvatar(
                radius: 36,
                backgroundColor: themeColor,
                backgroundImage:
                    fromAvatar.isNotEmpty ? NetworkImage(fromAvatar) : null,
                child:
                    fromAvatar.isEmpty
                        ? Text(
                          fromName.isNotEmpty ? fromName[0].toUpperCase() : '?',
                          style: TextStyle(
                            fontSize: 28,
                            color: textOnTheme,
                            fontWeight: FontWeight.bold,
                          ),
                        )
                        : null,
              ),
            ),
            const SizedBox(height: 12),
            Center(
              child: Text(
                fromName.isNotEmpty ? fromName : fromUserId,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                  color: themeColor,
                ),
              ),
            ),
            if (createdAt > 0) ...[
              const SizedBox(height: 4),
              Center(
                child: Text(
                  _formatDate(createdAt),
                  style: TextStyle(fontSize: 12, color: Colors.grey[500]),
                ),
              ),
            ],
            const SizedBox(height: 32),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: isLight ? Colors.grey[100] : Colors.grey[800],
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                message,
                style: const TextStyle(fontSize: 15, height: 1.6),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
