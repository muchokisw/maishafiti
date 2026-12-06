import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import '../../../../services/theme_notifier.dart';
import 'post_details.dart';
import 'add_post.dart';

class PostsListPage extends StatelessWidget {
  final String type;
  final String title;

  const PostsListPage({super.key, required this.type, required this.title});

  String _getRelativeDate(dynamic timestamp) {
    if (timestamp == null || timestamp == '') return 'Unknown Date';
    final DateTime date;
    if (timestamp is Timestamp) {
      date = timestamp.toDate();
    } else if (timestamp is num) {
      date = DateTime.fromMillisecondsSinceEpoch(timestamp.toInt());
    } else {
      return 'Unknown Date';
    }
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final d = DateTime(date.year, date.month, date.day);

    if (d == today) return "Today";
    if (d == yesterday) return "Yesterday";
    return DateFormat('d MMMM yyyy').format(date);
  }

  void _confirmDelete(BuildContext context, String postId) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            backgroundColor: isLight ? Colors.grey[100] : Colors.grey[900],
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
            title: const Text('Delete Post?'),
            content: const Text('This will permanently delete this post.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () {
                  FirebaseFirestore.instance
                      .collection('posts')
                      .doc(postId)
                      .delete();
                  Navigator.pop(context);
                },
                child: const Text('Delete'),
              ),
            ],
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final themeColor = isLight ? Colors.teal[900]! : Colors.teal[100]!;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios),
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
        stream: FirebaseFirestore.instance
            .collection('posts')
            .where('type', isEqualTo: type)
            .orderBy('timestamp', descending: true)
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

          final posts = snapshot.data!.docs.map((doc) {
            final post = Map<dynamic, dynamic>.from(doc.data() as Map);
            post['id'] = doc.id;
            return post;
          }).toList();

          final List<dynamic> itemsWithHeaders = [];
          String? lastDateHeader;

          for (var post in posts) {
            final dateHeader = _getRelativeDate(post['timestamp']);
            if (dateHeader != lastDateHeader) {
              itemsWithHeaders.add(dateHeader);
              lastDateHeader = dateHeader;
            }
            itemsWithHeaders.add(post);
          }

          return ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            itemCount: itemsWithHeaders.length + 1,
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

              final item = itemsWithHeaders[index - 1];

              if (item is String) {
                return Padding(
                  padding: const EdgeInsets.only(top: 24, bottom: 16, left: 20),
                  child: Text(
                    item.toUpperCase(),
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: Colors.grey[600],
                      letterSpacing: 1.2,
                    ),
                  ),
                );
              }

              final post = item as Map<dynamic, dynamic>;
              final thumbnailUrl = post['thumbnailUrl']?.toString() ?? '';
              final postType = post['type']?.toString() ?? '';
              final isPodcast = postType == 'podcast';

              return Card(
                margin: const EdgeInsets.only(bottom: 16),
                elevation: 0,
                color: isLight ? Colors.grey[100] : Colors.grey[900],
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
                child: InkWell(
                  onTap:
                      () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => PostDetailsPage(post: post),
                        ),
                      ),
                  borderRadius: BorderRadius.circular(24),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child:
                              thumbnailUrl.isNotEmpty
                                  ? Image.network(
                                    thumbnailUrl,
                                    width: 100,
                                    height: 80,
                                    fit: BoxFit.cover,
                                  )
                                  : Container(
                                    width: 100,
                                    height: 80,
                                    color: themeColor.withOpacity(0.1),
                                    child: Icon(
                                      isPodcast
                                          ? Icons.mic_none
                                          : Icons.article_outlined,
                                      color: themeColor,
                                      size: 32,
                                    ),
                                  ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                post['title']?.toString() ?? '',
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'By ${post['author']?.toString() ?? 'Unknown'}',
                                style: TextStyle(
                                  color: Colors.grey[600],
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                        PopupMenuButton<String>(
                          tooltip: '',
                          color: isLight ? Colors.grey[200] : Colors.grey[800],
                          elevation: 0,
                          position: PopupMenuPosition.under,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(24),
                          ),
                          icon: const Icon(Icons.more_vert, size: 20),
                          onSelected: (value) {
                            if (value == 'edit') {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => AddPostPage(post: post),
                                ),
                              );
                            } else if (value == 'delete') {
                              _confirmDelete(context, post['id'].toString());
                            }
                          },
                          itemBuilder:
                              (context) => [
                                const PopupMenuItem(
                                  value: 'edit',
                                  child: ListTile(
                                    leading: Icon(
                                      Icons.edit_outlined,
                                      size: 18,
                                    ),
                                    title: Text('Edit'),
                                    dense: true,
                                  ),
                                ),
                                const PopupMenuItem(
                                  value: 'delete',
                                  child: ListTile(
                                    leading: Icon(
                                      Icons.delete_outline,
                                      size: 18,
                                      color: Colors.red,
                                    ),
                                    title: Text(
                                      'Delete',
                                      style: TextStyle(color: Colors.red),
                                    ),
                                    dense: true,
                                  ),
                                ),
                              ],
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
