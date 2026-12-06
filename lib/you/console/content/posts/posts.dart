import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'add_post.dart';
import 'post_details.dart';
import 'posts_list.dart';

class PostsPage extends StatelessWidget {
  const PostsPage({super.key});

  Widget _buildCarouselSection(
    BuildContext context,
    String title,
    String type,
    List<Map<dynamic, dynamic>> posts,
    Color themeColor,
    bool isLight,
  ) {
    if (posts.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 44, right: 24),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              TextButton(
                onPressed:
                    () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder:
                            (context) =>
                                PostsListPage(type: type, title: title),
                      ),
                    ),
                child: Text('See all', style: TextStyle(color: themeColor)),
              ),
            ],
          ),
        ),
        //const SizedBox(height: 4),
        SizedBox(
          height: 200,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            physics: const BouncingScrollPhysics(),
            itemCount: posts.length,
            itemBuilder: (context, index) {
              final post = posts[index];
              final cardColor = isLight ? Colors.grey[100] : Colors.grey[900];
              final thumbnailUrl = post['thumbnailUrl']?.toString() ?? '';
              final isPodcast = type == 'podcast';

              return GestureDetector(
                onTap:
                    () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => PostDetailsPage(post: post),
                      ),
                    ),
                child: Container(
                  width: MediaQuery.of(context).size.width * 0.75,
                  margin: const EdgeInsets.all(8),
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
                                    height: 184,
                                    width: double.infinity,
                                    fit: BoxFit.cover,
                                  )
                                  : Container(
                                    height: 184,
                                    color: themeColor.withOpacity(0.1),
                                    width: double.infinity,
                                    child: Icon(
                                      isPodcast ? Icons.mic : Icons.article,
                                      color: themeColor,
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
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 4),
                              Icon(
                                isPodcast ? Icons.mic : Icons.article,
                                color: Colors.white.withOpacity(0.8),
                                size: 16,
                              ),
                            ],
                          ),
                        ),
                        Positioned(
                          top: 8,
                          right: 4,
                          child: PopupMenuButton<String>(
                            tooltip: '',
                            color: Colors.grey[900],
                            elevation: 0,
                            position: PopupMenuPosition.under,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            icon: const Icon(
                              Icons.more_vert,
                              color: Colors.white,
                              size: 20,
                            ),
                            onSelected: (value) {
                              if (value == 'edit') {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder:
                                        (context) => AddPostPage(post: post),
                                  ),
                                );
                              } else if (value == 'delete') {
                                showDialog(
                                  context: context,
                                  builder:
                                      (_) => AlertDialog(
                                        backgroundColor: Colors.grey[900],
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            24,
                                          ),
                                        ),
                                        title: const Text('Delete Post?'),
                                        content: const Text(
                                          'This will permanently delete this post.',
                                        ),
                                        actions: [
                                          TextButton(
                                            onPressed:
                                                () => Navigator.pop(context),
                                            child: const Text('Cancel'),
                                          ),
                                          TextButton(
                                            onPressed: () {
                                              FirebaseFirestore.instance
                                                  .collection('posts')
                                                  .doc(post['id'].toString())
                                                  .delete();
                                              Navigator.pop(context);
                                            },
                                            child: const Text(
                                              'Delete',
                                              style: TextStyle(
                                                color: Colors.red,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                );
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
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 8),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final themeColor = isLight ? Colors.teal[900]! : Colors.teal[100]!;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('posts')
            .orderBy('timestamp', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.article_outlined,
                    size: 64,
                    color: Colors.grey[400],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'No posts yet',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w500,
                      color: Colors.grey[500],
                    ),
                  ),
                ],
              ),
            );
          }

          final allPosts = snapshot.data!.docs.map((doc) {
            final post = Map<dynamic, dynamic>.from(doc.data() as Map);
            post['id'] = doc.id;
            return post;
          }).toList();

          final blogs =
              allPosts.where((p) => p['type']?.toString() == 'blog').toList();
          final podcasts =
              allPosts
                  .where((p) => p['type']?.toString() == 'podcast')
                  .toList();

          return ListView(
            padding: const EdgeInsets.symmetric(vertical: 24),
            children: [
              _buildCarouselSection(
                context,
                'Blog',
                'blog',
                blogs,
                themeColor,
                isLight,
              ),
              _buildCarouselSection(
                context,
                'Podcast',
                'podcast',
                podcasts,
                themeColor,
                isLight,
              ),
            ],
          );
        },
      ),
      floatingActionButton: Padding(
        padding: const EdgeInsets.only(bottom: 104),
        child: FloatingActionButton(
          heroTag: 'posts_add_fab',
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const AddPostPage()),
            );
          },
          backgroundColor: themeColor,
          foregroundColor: isLight ? Colors.white : Colors.black,
          elevation: 0,
          child: const Icon(Icons.add),
        ),
      ),
    );
  }
}
