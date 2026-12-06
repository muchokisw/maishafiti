import 'package:flutter/material.dart';
import '../../services/theme_notifier.dart';
import 'content/content.dart';
import 'support/main_panel.dart';
import 'users/users_list.dart';

class ConsolePage extends StatefulWidget {
  const ConsolePage({super.key});

  @override
  State<ConsolePage> createState() => _ConsolePageState();
}

class _ConsolePageState extends State<ConsolePage> {
  int _selectedIndex = 0;

  static const _labels = ['Content', 'Users', 'Messages'];
  static const _icons = [
    Icons.article_outlined,
    Icons.people_outline,
    Icons.chat_bubble_outline,
  ];

  Widget _buildBody() {
    switch (_selectedIndex) {
      case 0:
        return const ContentPage(embedded: true);
      case 1:
        return const UsersListPage();
      case 2:
        return const SupportMainPanel(embedded: true);
      default:
        return const SizedBox.shrink();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final themeColor = isLight ? Colors.teal[900]! : Colors.teal[100]!;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios, color: themeColor),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: null,
        toolbarHeight: 84,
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
      body: Stack(
        children: [
          Positioned.fill(child: _buildBody()),
          Positioned(
            bottom: 24,
            left: 24,
            right: 24,
            child: Container(
              height: 84,
              decoration: BoxDecoration(
                color: isLight ? Colors.grey[100] : Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(32),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: List.generate(_labels.length, (i) {
                  final selected = _selectedIndex == i;
                  final pillColor =
                      isLight ? Colors.teal[900]! : Colors.teal[100]!;
                  final iconOnPill = isLight ? Colors.white : Colors.black;
                  return Expanded(
                    child: InkWell(
                      onTap: () => setState(() => _selectedIndex = i),
                      borderRadius: BorderRadius.circular(32),
                      child: SizedBox(
                        height: 84,
                        child: Center(
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: selected ? pillColor : Colors.transparent,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Icon(
                              _icons[i],
                              color: selected ? iconOnPill : themeColor,
                              size: 24,
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
