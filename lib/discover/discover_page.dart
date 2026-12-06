import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:maishafiti/discover/chat_page.dart';
import 'package:maishafiti/discover/posts/post_details.dart';
import 'package:maishafiti/discover/posts/posts_list.dart';
import '../services/theme_notifier.dart';
import 'policies/policy_details.dart';
import 'policies/policy_list.dart';

class DiscoverPage extends StatefulWidget {
  const DiscoverPage({super.key});

  @override
  State<DiscoverPage> createState() => _DiscoverPageState();
}

class _DiscoverPageState extends State<DiscoverPage> {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();

  List<Map<dynamic, dynamic>> _allPosts = [];
  List<Map<dynamic, dynamic>> _allPolicies = [];
  List<Map<dynamic, dynamic>>? _featuredItems;
  bool _isLoading = true;
  int _loadedStreams = 0;
  StreamSubscription<QuerySnapshot>? _postsSub;
  StreamSubscription<QuerySnapshot>? _policiesSub;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() {
      if (mounted) {
        setState(() {
          _searchQuery = _searchController.text;
        });
      }
    });
    _searchFocusNode.addListener(() {
      if (mounted) {
        setState(() {});
      }
    });
    _listenToCollections();
  }

  @override
  void dispose() {
    _postsSub?.cancel();
    _policiesSub?.cancel();
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  void _listenToCollections() {
    _postsSub = FirebaseFirestore.instance
        .collection('posts')
        .orderBy('timestamp', descending: true)
        .snapshots()
        .listen(
          (snap) {
            if (!mounted) return;
            final posts =
                snap.docs
                    .map((doc) {
                      final post = Map<dynamic, dynamic>.from(
                        doc.data() as Map,
                      );
                      post['id'] = doc.id;
                      return post;
                    })
                    .where(
                      (p) =>
                          p['title']?.toString().isNotEmpty == true &&
                          p['thumbnailUrl']?.toString().isNotEmpty == true,
                    )
                    .toList();
            setState(() {
              _allPosts = posts;
              _featuredItems = _pickFeatured(_allPosts);
              if (_loadedStreams < 2) _loadedStreams++;
              if (_isLoading && _loadedStreams >= 2) _isLoading = false;
            });
          },
          onError: (_) {
            if (mounted) setState(() => _isLoading = false);
          },
        );

    _policiesSub = FirebaseFirestore.instance
        .collection('policies')
        .orderBy('timestamp', descending: true)
        .snapshots()
        .listen(
          (snap) {
            if (!mounted) return;
            setState(() {
              _allPolicies =
                  snap.docs.map((doc) {
                    final policy = Map<dynamic, dynamic>.from(
                      doc.data() as Map,
                    );
                    policy['id'] = doc.id;
                    return policy;
                  }).toList();
              if (_loadedStreams < 2) _loadedStreams++;
              if (_isLoading && _loadedStreams >= 2) _isLoading = false;
            });
          },
          onError: (_) {
            if (mounted) setState(() => _isLoading = false);
          },
        );
  }

  List<Map<dynamic, dynamic>> _pickFeatured(List<Map<dynamic, dynamic>> items) {
    if (items.isEmpty) return [];
    final List<Map<dynamic, dynamic>> pool = List.from(items)..shuffle();
    return pool.take(5).toList();
  }

  Widget _buildFeaturedSection(
    BuildContext context,
    List<Map<dynamic, dynamic>> posts,
    Color themeColor,
    bool isLight,
  ) {
    if (posts.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(left: 44, right: 24),
          child: Text(
            'Featured',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
        ),
        //const SizedBox(height: 8),
        SizedBox(
          height: 340,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            physics: const BouncingScrollPhysics(),
            itemCount: posts.length,
            itemBuilder: (context, index) {
              final post = posts[index];
              final cardColor = isLight ? Colors.grey[100] : Colors.grey[900];
              final thumbnailUrl = post['thumbnailUrl']?.toString() ?? '';
              final type = post['type']?.toString() ?? '';
              final isPolicy = post.containsKey('policyNumber');
              final isPodcast = type.toLowerCase() == 'podcast';

              return GestureDetector(
                onTap:
                    () =>
                        isPolicy
                            ? Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder:
                                    (context) =>
                                        PolicyDetailsPage(policy: post),
                              ),
                            )
                            : Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder:
                                    (context) => PostDetailsPage(post: post),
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
                          height: 340,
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
                                        height: 340,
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
                                  Colors.transparent,
                                  Colors.black.withOpacity(0.8),
                                ],
                                stops: const [0, 0.5, 1.0],
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          bottom: 20,
                          left: 20,
                          right: 20,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                (post['title'] ?? post['name'])?.toString() ??
                                    '',
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 4),
                              Icon(
                                isPolicy
                                    ? Symbols.health_and_safety
                                    : (isPodcast
                                        ? Symbols.mic
                                        : Symbols.article),
                                color: Colors.white.withOpacity(0.8),
                                size: 16,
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
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _buildSearchBar(bool isLight, Color themeColor) {
    final bool showThemeToggle = kIsWeb || !_searchFocusNode.hasFocus;

    return TextField(
      controller: _searchController,
      focusNode: _searchFocusNode,
      //textAlign: TextAlign.center,
      decoration: InputDecoration(
        filled: true,
        fillColor: isLight ? Colors.grey[100] : Colors.grey[900],
        hintText: 'Search MaishaFiti',
        hintStyle: TextStyle(color: Colors.grey[600]),
        prefixIcon: null,
        suffixIcon: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_searchQuery.isNotEmpty)
              IconButton(
                icon: const Icon(Icons.clear),
                onPressed: () => _searchController.clear(),
              ),
            if (showThemeToggle)
              ValueListenableBuilder<ThemeMode>(
                valueListenable: ThemeNotifier.themeMode,
                builder: (context, mode, _) {
                  final currentIsLight =
                      mode == ThemeMode.light ||
                      (mode == ThemeMode.system &&
                          MediaQuery.of(context).platformBrightness ==
                              Brightness.light);
                  return IconButton(
                    tooltip: 'Toggle theme',
                    icon: Icon(
                      currentIsLight ? Icons.brightness_4 : Icons.brightness_6,
                      color: themeColor,
                    ),
                    onPressed: ThemeNotifier.toggleTheme,
                  );
                },
              ),
          ],
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(24),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(24),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(24),
          borderSide: BorderSide(color: themeColor, width: 2.0),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 10,
        ),
      ),
    );
  }

  Widget _buildSearchResultCard(
    BuildContext context,
    Map<dynamic, dynamic> item,
    bool isLight,
    Color themeColor,
  ) {
    final isPolicy = item.containsKey('policyNumber');
    final title = (item['title'] ?? item['name'])?.toString() ?? '';
    final imageUrl =
        (item['thumbnailUrl'] ?? item['imageUrl'])?.toString() ?? '';
    final type =
        isPolicy
            ? 'policy'
            : (item['type']?.toString().toLowerCase() ?? 'blog');
    final cardColor = isLight ? Colors.grey[100] : Colors.grey[900];

    return GestureDetector(
      onTap: () {
        if (isPolicy) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => PolicyDetailsPage(policy: item),
            ),
          );
        } else {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => PostDetailsPage(post: item),
            ),
          );
        }
      },
      child: Container(
        height: 184,
        margin: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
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
                        ? Image.network(
                          imageUrl,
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
                            isPolicy
                                ? Symbols.health_and_safety
                                : (type == 'podcast'
                                    ? Symbols.mic
                                    : Symbols.article),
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
                      title,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Icon(
                      isPolicy
                          ? Symbols.health_and_safety
                          : (type == 'podcast' ? Symbols.mic : Symbols.article),
                      color: Colors.white.withOpacity(0.8),
                      size: 14,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPolicyCarouselSection(
    BuildContext context,
    String title,
    String category,
    List<Map<dynamic, dynamic>> policies,
    Color themeColor,
    bool isLight,
  ) {
    if (policies.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 44, right: 24),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              InkWell(
                onTap:
                    () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder:
                            (context) => PolicyListPage(
                              category: category,
                              title: title,
                            ),
                      ),
                    ),
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: themeColor,
                  ),
                ),
              ),
              InkWell(
                onTap:
                    () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder:
                            (context) => PolicyListPage(
                              category: category,
                              title: title,
                            ),
                      ),
                    ),
                child: Text(
                  'See All',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: themeColor,
                  ),
                ),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 200,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            physics: const BouncingScrollPhysics(),
            itemCount: policies.length,
            itemBuilder: (context, index) {
              final policy = policies[index];
              final cardColor = isLight ? Colors.grey[100] : Colors.grey[900];
              final imageUrl = policy['imageUrl']?.toString() ?? '';

              return GestureDetector(
                onTap:
                    () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => PolicyDetailsPage(policy: policy),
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
                              imageUrl.isNotEmpty
                                  ? Image.network(
                                    imageUrl,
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
          ),
        ),
        const SizedBox(height: 8),
      ],
    );
  }

  Widget _buildPostCarouselSection(
    // Renamed to _buildPostCarouselSection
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
              InkWell(
                onTap:
                    () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder:
                            (context) =>
                                PostsListPage(type: type, title: title),
                      ),
                    ),
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: themeColor,
                  ),
                ),
              ),
              InkWell(
                onTap:
                    () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder:
                            (context) =>
                                PostsListPage(type: type, title: title),
                      ),
                    ),
                child: Text(
                  'See All',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: themeColor,
                  ),
                ),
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
                                      type == 'podcast'
                                          ? Icons.mic
                                          : Icons.article,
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

  Widget _buildSkeletonLoader() {
    return ListView(
      padding: const EdgeInsets.only(top: 0, bottom: 24),
      children: [
        const Padding(
          padding: EdgeInsets.only(left: 44, top: 16),
          child: _Skeleton(width: 100, height: 24),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 340,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: 3,
            itemBuilder:
                (context, index) => const Padding(
                  padding: EdgeInsets.all(8.0),
                  child: _Skeleton(width: 300, height: 340, borderRadius: 24),
                ),
          ),
        ),
        const SizedBox(height: 24),
        ...List.generate(
          2,
          (index) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(left: 44, bottom: 12),
                child: _Skeleton(width: 150, height: 20),
              ),
              SizedBox(
                height: 200,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: 3,
                  itemBuilder:
                      (context, index) => const Padding(
                        padding: EdgeInsets.all(8.0),
                        child: _Skeleton(
                          width: 260,
                          height: 184,
                          borderRadius: 24,
                        ),
                      ),
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final Color themeColor =
        isLight ? Colors.teal.shade900 : Colors.teal.shade100;

    return Scaffold(
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.transparent,
        toolbarHeight: 92,
        titleSpacing: 0,
        title: Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
          child: _buildSearchBar(isLight, themeColor),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: Builder(
              builder: (context) {
                if (_isLoading) {
                  return _buildSkeletonLoader();
                }

                if (_allPosts.isEmpty && _allPolicies.isEmpty) {
                  return const Center(child: Text('No content found'));
                }

                final blogs =
                    _allPosts
                        .where((p) => p['type']?.toString() == 'blog')
                        .toList();
                final podcasts =
                    _allPosts
                        .where((p) => p['type']?.toString() == 'podcast')
                        .toList();
                final individualPolicies =
                    _allPolicies
                        .where(
                          (p) =>
                              p['category']?.toString().toLowerCase() ==
                              'individual',
                        )
                        .toList();
                final corporatePolicies =
                    _allPolicies
                        .where(
                          (p) =>
                              p['category']?.toString().toLowerCase() ==
                              'corporate',
                        )
                        .toList();

                List<Map<dynamic, dynamic>> searchResults = [];
                if (_searchQuery.isNotEmpty) {
                  final query = _searchQuery.toLowerCase();
                  searchResults.addAll(
                    _allPosts.where(
                      (p) =>
                          (p['title']?.toString().toLowerCase() ?? '').contains(
                            query,
                          ) ||
                          (p['author']?.toString().toLowerCase() ?? '')
                              .contains(query),
                    ),
                  );
                  searchResults.addAll(
                    _allPolicies.where(
                      (p) =>
                          (p['name']?.toString().toLowerCase() ?? '').contains(
                            query,
                          ) ||
                          (p['shortDescription']?.toString().toLowerCase() ??
                                  '')
                              .contains(query),
                    ),
                  );
                }

                return ListView(
                  padding: const EdgeInsets.only(top: 0, bottom: 24),
                  children: [
                    if (_searchQuery.isNotEmpty) ...[
                      if (searchResults.isEmpty)
                        const Center(
                          child: Padding(
                            padding: EdgeInsets.only(top: 60),
                            child: Text(
                              'No matching content found',
                              style: TextStyle(color: Colors.grey),
                            ),
                          ),
                        )
                      else
                        ...searchResults.map(
                          (item) => _buildSearchResultCard(
                            context,
                            item,
                            isLight,
                            themeColor,
                          ),
                        ),
                    ] else ...[
                      if (_featuredItems != null && _featuredItems!.isNotEmpty)
                        _buildFeaturedSection(
                          context,
                          _featuredItems!,
                          themeColor,
                          isLight,
                        ),
                      _buildPolicyCarouselSection(
                        context,
                        'Individual Policies',
                        'individual',
                        individualPolicies,
                        const Color(0xFFC62828),
                        isLight,
                      ),
                      _buildPolicyCarouselSection(
                        context,
                        'Corporate Policies',
                        'corporate',
                        corporatePolicies,
                        const Color(0xFFC62828),
                        isLight,
                      ),
                      _buildPostCarouselSection(
                        context,
                        'Podcast',
                        'podcast',
                        podcasts,
                        themeColor,
                        isLight,
                      ),
                      _buildPostCarouselSection(
                        context,
                        'Blog',
                        'blog',
                        blogs,
                        themeColor,
                        isLight,
                      ),
                    ],
                  ],
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        heroTag: 'discover_chat_fab',
        onPressed: () {
          Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (context) => const ChatPage()));
        },
        backgroundColor: themeColor,
        foregroundColor: isLight ? Colors.white : Colors.black,
        elevation: 0,
        child: const Icon(Icons.auto_awesome),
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
