import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../services/theme_notifier.dart';
import 'post_details.dart';

class PostsListPage extends StatelessWidget {
  final String type;
  final String title;

  const PostsListPage({super.key, required this.type, required this.title});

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
                .collection('posts')
                .where('type', isEqualTo: type)
                .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(
              child: Text('No posts found in this category.'),
            );
          }

          final posts =
              snapshot.data!.docs.map((doc) {
                  final post = Map<dynamic, dynamic>.from(doc.data() as Map);
                  post['id'] = doc.id;
                  return post;
                }).toList()
                ..sort((a, b) {
                  final ta = (a['timestamp'] as num?)?.toInt() ?? 0;
                  final tb = (b['timestamp'] as num?)?.toInt() ?? 0;
                  return tb.compareTo(ta);
                });

          return ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            itemCount: posts.length + 1,
            itemBuilder: (context, index) {
              if (index == 0) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 32),
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: themeColor,
                    ),
                    textAlign: TextAlign.center,
                  ),
                );
              }

              final post = posts[index - 1];
              final thumbnailUrl = post['thumbnailUrl']?.toString() ?? '';
              final postType = post['type']?.toString() ?? '';
              final isPodcast = postType == 'podcast';
              final cardColor = isLight ? Colors.grey[100] : Colors.grey[900];

              return GestureDetector(
                onTap:
                    () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => PostDetailsPage(post: post),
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
                              thumbnailUrl.isNotEmpty
                                  ? Image.network(
                                    thumbnailUrl,
                                    fit: BoxFit.cover,
                                    loadingBuilder: (context, child, progress) {
                                      if (progress == null) return child;
                                      return const _Skeleton(
                                        width: double.infinity,
                                        height: 184,
                                        borderRadius: 24,
                                      );
                                    },
                                    errorBuilder:
                                        (context, error, stackTrace) =>
                                            Container(color: cardColor),
                                  )
                                  : Center(
                                    child: Icon(
                                      isPodcast ? Icons.mic : Icons.article,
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
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                post['title']?.toString() ?? '',
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'By ${post['author']?.toString() ?? 'Unknown'}',
                                style: TextStyle(
                                  color: Colors.white.withOpacity(0.8),
                                  fontSize: 13,
                                ),
                              ),
                            ],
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

class _Skeleton extends StatefulWidget {
  final double width;
  final double height;
  final double borderRadius;

  const _Skeleton({
    required this.width,
    required this.height,
    this.borderRadius = 8,
  });

  @override
  State<_Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<_Skeleton>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    )..repeat(reverse: true);
    _animation = Tween<double>(begin: 0.4, end: 0.8).animate(_controller);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    return FadeTransition(
      opacity: _animation,
      child: Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          color: isLight ? Colors.grey[300] : Colors.grey[800],
          borderRadius: BorderRadius.circular(widget.borderRadius),
        ),
      ),
    );
  }
}
