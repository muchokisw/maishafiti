import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:maishafiti/services/theme_notifier.dart';
import 'buy_policy.dart';

class PolicyDetailsPage extends StatefulWidget {
  final Map<dynamic, dynamic> policy;

  const PolicyDetailsPage({super.key, required this.policy});

  @override
  State<PolicyDetailsPage> createState() => _PolicyDetailsPageState();
}

class _PolicyDetailsPageState extends State<PolicyDetailsPage> {
  late QuillController _descriptionController;

  @override
  void initState() {
    super.initState();
    final raw = widget.policy['shortDescription']?.toString() ?? '';
    if (raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          _descriptionController = QuillController(
            document: Document.fromJson(decoded),
            selection: const TextSelection.collapsed(offset: 0),
            readOnly: true,
          );
          return;
        }
      } catch (_) {}
      _descriptionController = QuillController(
        document: Document()..insert(0, raw),
        selection: const TextSelection.collapsed(offset: 0),
        readOnly: true,
      );
    } else {
      _descriptionController = QuillController.basic()..readOnly = true;
    }
  }

  @override
  void dispose() {
    _descriptionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final themeColor = const Color(0xFFC62828);
    final String imageUrl = widget.policy['imageUrl']?.toString() ?? '';

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios, color: themeColor),
          onPressed: () => Navigator.of(context).pop(),
        ),
        toolbarHeight: 72,
        actions: [
          ValueListenableBuilder<ThemeMode>(
            valueListenable: ThemeNotifier.themeMode,
            builder: (context, mode, _) {
              return IconButton(
                icon: Icon(
                  mode == ThemeMode.light
                      ? Icons.brightness_4
                      : Icons.brightness_6,
                  color: themeColor,
                ),
                onPressed: () => ThemeNotifier.toggleTheme(),
              );
            },
          ),
          const SizedBox(width: 16),
        ],
      ),
      body: Stack(
        children: [
          SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: Stack(
                      children: [
                        SizedBox(
                          width: double.infinity,
                          height: 250,
                          child:
                              imageUrl.isNotEmpty
                                  ? Image.network(
                                    imageUrl,
                                    width: double.infinity,
                                    height: 250,
                                    fit: BoxFit.cover,
                                  )
                                  : Container(
                                    color:
                                        isLight
                                            ? Colors.grey[100]
                                            : Colors.grey[900],
                                    child: Center(
                                      child: Icon(
                                        Icons.health_and_safety,
                                        color: themeColor.withOpacity(0.5),
                                        size: 48,
                                      ),
                                    ),
                                  ),
                        ),
                        Positioned.fill(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Colors.transparent,
                                  Colors.black.withOpacity(0.75),
                                ],
                                stops: const [0.4, 1.0],
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          bottom: 20,
                          left: 20,
                          right: 20,
                          child: Text(
                            widget.policy['name']?.toString() ?? '',
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(24.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // const SizedBox(height: 8),
                      // Row(
                      //   children: [
                      //     Icon(
                      //       Icons.verified_user_outlined,
                      //       size: 16,
                      //       color: Colors.grey[600],
                      //     ),
                      //     const SizedBox(width: 4),
                      //     Text(
                      //       policy['category'] ?? '',
                      //       style: TextStyle(
                      //         color: themeColor,
                      //         fontWeight: FontWeight.bold,
                      //         fontSize: 12,
                      //       ),
                      //     ),
                      //   ],
                      // ),
                      // const SizedBox(height: 24),
                      // Display description once, without extra title
                      QuillEditor.basic(
                        controller: _descriptionController,
                        config: const QuillEditorConfig(
                          scrollable: false,
                          padding: EdgeInsets.zero,
                        ),
                      ),
                      const SizedBox(height: 120),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                IgnorePointer(
                  child: Container(
                    height: 48,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Theme.of(
                            context,
                          ).scaffoldBackgroundColor.withOpacity(0.0),
                          Theme.of(context).scaffoldBackgroundColor,
                        ],
                      ),
                    ),
                  ),
                ),
                Container(
                  color: Theme.of(context).scaffoldBackgroundColor,
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
                  child: SizedBox(
                    height: 52,
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder:
                                (context) =>
                                    BuyPolicyPage(policy: widget.policy),
                          ),
                        );
                      },
                      style: FilledButton.styleFrom(
                        backgroundColor: themeColor,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(48),
                        ),
                      ),
                      child: const Text(
                        'Get Started',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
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
}
