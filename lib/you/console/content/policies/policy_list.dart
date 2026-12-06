import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import '../../../../services/theme_notifier.dart';
import 'policy_details.dart';
import 'add_policy.dart';

class PolicyListPage extends StatelessWidget {
  final String category;
  final String title;

  const PolicyListPage({
    super.key,
    required this.category,
    required this.title,
  });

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

  void _confirmDelete(BuildContext context, String policyId) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            backgroundColor: isLight ? Colors.grey[100] : Colors.grey[900],
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
            title: const Text('Delete Policy?'),
            content: const Text('This will permanently delete this policy.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () {
                  FirebaseFirestore.instance
                      .collection('policies')
                      .doc(policyId)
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
            .collection('policies')
            .where('category', isEqualTo: category)
            .orderBy('timestamp', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(
              child: Text('No policies found in this category'),
            );
          }

          final policies = snapshot.data!.docs.map((doc) {
            final p = Map<dynamic, dynamic>.from(doc.data() as Map);
            p['id'] = doc.id;
            return p;
          }).toList();

          final List<dynamic> itemsWithHeaders = [];
          String? lastDateHeader;

          for (var policy in policies) {
            final dateHeader = _getRelativeDate(policy['timestamp']);
            if (dateHeader != lastDateHeader) {
              itemsWithHeaders.add(dateHeader);
              lastDateHeader = dateHeader;
            }
            itemsWithHeaders.add(policy);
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

              final policy = item as Map<dynamic, dynamic>;
              final imageUrl = policy['imageUrl']?.toString() ?? '';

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
                          builder:
                              (context) => PolicyDetailsPage(policy: policy),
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
                              imageUrl.isNotEmpty
                                  ? Image.network(
                                    imageUrl,
                                    width: 100,
                                    height: 80,
                                    fit: BoxFit.cover,
                                  )
                                  : Container(
                                    width: 100,
                                    height: 80,
                                    color: themeColor.withOpacity(0.1),
                                    child: Icon(
                                      Icons.health_and_safety_outlined,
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
                                policy['name']?.toString() ?? '',
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                policy['policyNumber']?.toString() ?? '',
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
                                  builder:
                                      (context) =>
                                          AddPolicyPage(policy: policy),
                                ),
                              );
                            } else if (value == 'delete') {
                              _confirmDelete(context, policy['id'].toString());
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
