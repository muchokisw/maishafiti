import 'package:flutter/material.dart';
import '../../../services/theme_notifier.dart';
import 'posts/posts.dart';
import 'policies/policies.dart';

class ContentPage extends StatefulWidget {
  final bool embedded;
  const ContentPage({super.key, this.embedded = false});

  @override
  State<ContentPage> createState() => _ContentPageState();
}

class _ContentPageState extends State<ContentPage> {
  int _currentIndex = 0;
  final PageController _pageController = PageController();

  final List<Widget> _pages = [const PostsPage(), const PoliciesPage()];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _onCategoryTapped(int index) {
    setState(() {
      _currentIndex = index;
      _pageController.jumpToPage(index);
    });
  }

  Widget _buildTopSelector(Color? themeColor) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _buildSelectorItem('Posts', 0, themeColor),
        _buildSelectorItem('Policies', 1, themeColor),
      ],
    );
  }

  Widget _buildSelectorItem(String label, int index, Color? themeColor) {
    final isSelected = _currentIndex == index;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child:
          isSelected
              ? FilledButton(
                onPressed: () {},
                style: FilledButton.styleFrom(backgroundColor: themeColor),
                child: Text(label),
              )
              : TextButton(
                onPressed: () => _onCategoryTapped(index),
                child: Text(label),
              ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar:
          widget.embedded
              ? null
              : AppBar(
                leading: IconButton(
                  icon: const Icon(Icons.arrow_back_ios),
                  onPressed: () => Navigator.of(context).pop(),
                ),
                title: null,
                toolbarHeight: 72,
                backgroundColor: Colors.transparent,
                elevation: 0,
                actions: [
                  ValueListenableBuilder<ThemeMode>(
                    valueListenable: ThemeNotifier.themeMode,
                    builder: (context, mode, _) {
                      final isLight =
                          mode == ThemeMode.light ||
                          (mode == ThemeMode.system &&
                              MediaQuery.of(context).platformBrightness ==
                                  Brightness.light);
                      final Color themeColor =
                          isLight ? Colors.teal[900]! : Colors.teal[100]!;
                      return IconButton(
                        icon: Icon(
                          isLight ? Icons.brightness_4 : Icons.brightness_6,
                          color: themeColor,
                        ),
                        onPressed: () => ThemeNotifier.toggleTheme(),
                      );
                    },
                  ),
                  const SizedBox(width: 16),
                ],
              ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
            child: ValueListenableBuilder<ThemeMode>(
              valueListenable: ThemeNotifier.themeMode,
              builder: (context, mode, _) {
                final isLight =
                    mode == ThemeMode.light ||
                    (mode == ThemeMode.system &&
                        MediaQuery.of(context).platformBrightness ==
                            Brightness.light);
                final Color themeColor =
                    isLight ? Colors.teal[900]! : Colors.teal[100]!;
                return Text(
                  'Content',
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: themeColor,
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          ValueListenableBuilder<ThemeMode>(
            valueListenable: ThemeNotifier.themeMode,
            builder: (context, mode, _) {
              final isLight =
                  mode == ThemeMode.light ||
                  (mode == ThemeMode.system &&
                      MediaQuery.of(context).platformBrightness ==
                          Brightness.light);
              final Color themeColor =
                  isLight ? Colors.teal[900]! : Colors.teal[100]!;
              return _buildTopSelector(themeColor);
            },
          ),
          const SizedBox(height: 16),
          Expanded(
            child: PageView(
              controller: _pageController,
              physics: const NeverScrollableScrollPhysics(),
              children: _pages,
            ),
          ),
        ],
      ),
    );
  }
}
