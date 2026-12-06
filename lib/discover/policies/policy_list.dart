import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../services/theme_notifier.dart';
import 'policy_details.dart';

class PolicyListPage extends StatefulWidget {
  final String category;
  final String title;

  const PolicyListPage({
    super.key,
    required this.category,
    required this.title,
  });

  @override
  State<PolicyListPage> createState() => _PolicyListPageState();
}

class _PolicyListPageState extends State<PolicyListPage> {
  late String _selectedCategory;

  @override
  void initState() {
    super.initState();
    _selectedCategory = widget.category;
  }

  Widget _buildCategorySelector(Color? themeColor) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children:
          ['individual', 'corporate'].map((cat) {
            final label = cat[0].toUpperCase() + cat.substring(1);
            final isSelected = _selectedCategory == cat;
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child:
                  isSelected
                      ? FilledButton(
                        onPressed: () {},
                        style: FilledButton.styleFrom(
                          backgroundColor: themeColor,
                          foregroundColor: Colors.white,
                        ),
                        child: Text(label),
                      )
                      : TextButton(
                        onPressed:
                            () => setState(() => _selectedCategory = cat),
                        style: TextButton.styleFrom(
                          foregroundColor: themeColor,
                        ),
                        child: Text(label),
                      ),
            );
          }).toList(),
    );
  }

  Widget _buildTitle() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        'Jubilee Health Insurance',
        style: Theme.of(context).textTheme.headlineMedium?.copyWith(
          fontWeight: FontWeight.bold,
          color: const Color(0xFFC62828), // Jubilee Red
        ),
        textAlign: TextAlign.center,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final themeColor = const Color(0xFFC62828);
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios, color: themeColor),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: null,
        centerTitle: true,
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
      body: StreamBuilder<QuerySnapshot>(
        stream:
            FirebaseFirestore.instance
                .collection('policies')
                .where('category', isEqualTo: _selectedCategory)
                .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return _PolicySkeleton(
              buildTitle: _buildTitle,
              buildCategorySelector: () => _buildCategorySelector(themeColor),
              isLight: isLight,
            );
          }

          if (snapshot.hasError ||
              !snapshot.hasData ||
              snapshot.data!.docs.isEmpty) {
            return ListView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              children: [
                _buildTitle(),
                const SizedBox(height: 8),
                _buildCategorySelector(themeColor),
                const SizedBox(height: 32),
                const Center(child: Text('No policies found.')),
              ],
            );
          }

          final policies =
              snapshot.data!.docs.map((doc) {
                  final p = Map<dynamic, dynamic>.from(doc.data() as Map);
                  p['id'] = doc.id;
                  return p;
                }).toList()
                ..sort((a, b) {
                  final ta = (a['timestamp'] as num?)?.toInt() ?? 0;
                  final tb = (b['timestamp'] as num?)?.toInt() ?? 0;
                  return tb.compareTo(ta);
                });

          return ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            itemCount: policies.length + 2,
            itemBuilder: (context, index) {
              if (index == 0) {
                return _buildTitle();
              }
              if (index == 1) {
                return Column(
                  children: [
                    const SizedBox(height: 8),
                    _buildCategorySelector(themeColor),
                    const SizedBox(height: 32),
                  ],
                );
              }

              final policy = policies[index - 2];
              final imageUrl = policy['imageUrl']?.toString() ?? '';

              final cardColor = isLight ? Colors.grey[100] : Colors.grey[900];

              return GestureDetector(
                onTap:
                    () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => PolicyDetailsPage(policy: policy),
                      ),
                    ),
                child: Container(
                  height: 184,
                  margin: const EdgeInsets.only(bottom: 16),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: Stack(
                      children: [
                        Container(
                          height: 184,
                          width: double.infinity,
                          decoration: BoxDecoration(color: cardColor),
                          child:
                              imageUrl.isNotEmpty
                                  ? Image.network(imageUrl, fit: BoxFit.cover)
                                  : Center(
                                    child: Icon(
                                      Icons.health_and_safety,
                                      color: themeColor.withOpacity(0.5),
                                      size: 48,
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
                                  Colors.black.withOpacity(0.7),
                                ],
                                stops: const [0.4, 1.0],
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          bottom: 12,
                          left: 20,
                          right: 20,
                          child: Text(
                            policy['name']?.toString() ?? '',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _PolicySkeleton extends StatefulWidget {
  final Widget Function() buildTitle;
  final Widget Function() buildCategorySelector;
  final bool isLight;
  const _PolicySkeleton({
    required this.buildTitle,
    required this.buildCategorySelector,
    required this.isLight,
  });
  @override
  State<_PolicySkeleton> createState() => _PolicySkeletonState();
}

class _PolicySkeletonState extends State<_PolicySkeleton>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _anim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
    _anim = Tween<double>(begin: 0.3, end: 0.7).animate(_ctrl);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final base = widget.isLight ? Colors.grey[300]! : Colors.grey[800]!;
    return AnimatedBuilder(
      animation: _anim,
      builder: (_, __) {
        final color = base.withOpacity(_anim.value + 0.3);
        return ListView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          children: [
            widget.buildTitle(),
            const SizedBox(height: 8),
            widget.buildCategorySelector(),
            const SizedBox(height: 32),
            ...List.generate(4, (_) => _skeletonCard(color)),
          ],
        );
      },
    );
  }

  Widget _skeletonCard(Color color) {
    return Container(
      height: 184,
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(24),
      ),
    );
  }
}
