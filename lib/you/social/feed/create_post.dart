import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../../../services/notification_service.dart';
import '../../../services/theme_notifier.dart';

class CreatePostPage extends StatefulWidget {
  const CreatePostPage({super.key});

  @override
  State<CreatePostPage> createState() => _CreatePostPageState();
}

class _CreatePostPageState extends State<CreatePostPage> {
  final _fs = FirebaseFirestore.instance;
  final TextEditingController _contentCtrl = TextEditingController();
  final TextEditingController _groupSearchCtrl = TextEditingController();
  final ImagePicker _picker = ImagePicker();

  late final String _uid;
  late Future<List<_LiveSessionOption>> _sessionsFuture;
  late Future<List<_GroupOption>> _groupsFuture;
  _LiveSessionOption? _selectedSession;
  _GroupOption? _selectedGroup;
  Uint8List? _imageBytes;
  String? _imageUrl;
  bool _postToGroup = false;
  bool _isUploadingImage = false;
  bool _isPosting = false;

  Set<Polyline> _activityPolylines = {};
  LatLng _activityCenter = const LatLng(-1.2921, 36.8219);

  @override
  void initState() {
    super.initState();
    _uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    _sessionsFuture = _fetchLiveSessions();
    _groupsFuture = _fetchMyGroups();
  }

  @override
  void dispose() {
    _contentCtrl.dispose();
    _groupSearchCtrl.dispose();
    super.dispose();
  }

  Future<List<_GroupOption>> _fetchMyGroups() async {
    if (_uid.isEmpty) return [];

    final snap =
        await _fs
            .collection('groupMembers')
            .where('userId', isEqualTo: _uid)
            .get();
    if (snap.docs.isEmpty) return [];

    final groups = <_GroupOption>[];
    for (final doc in snap.docs) {
      if (doc.data()['isActive'] != true) continue;
      final groupId = doc.data()['groupId']?.toString() ?? '';
      if (groupId.isEmpty) continue;
      final gSnap = await _fs.collection('groups').doc(groupId).get();
      if (!gSnap.exists) continue;
      final gMap = gSnap.data()!;
      groups.add(
        _GroupOption(
          id: groupId,
          name: (gMap['name'] ?? 'Unnamed Group').toString(),
        ),
      );
    }

    groups.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return groups;
  }

  Future<List<_LiveSessionOption>> _fetchLiveSessions() async {
    if (_uid.isEmpty) return [];
    final snap =
        await FirebaseFirestore.instance
            .collection('liveSessions')
            .doc(_uid)
            .collection('sessions')
            .get();
    if (snap.docs.isEmpty) return [];

    final sessions = <_LiveSessionOption>[];
    for (final doc in snap.docs) {
      sessions.add(_LiveSessionOption.fromMap(doc.id, doc.data()));
    }

    sessions.sort((a, b) => b.startTime.compareTo(a.startTime));
    return sessions;
  }

  Future<void> _pickSession() async {
    final sessions = await _sessionsFuture;
    if (!mounted) return;

    if (sessions.isEmpty) {
      NotificationService.showTopFlushbar(
        'No live sessions available to share.',
      );
      return;
    }

    final picked = await showModalBottomSheet<_LiveSessionOption>(
      context: context,
      isDismissible: true,
      enableDrag: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black26,
      builder: (ctx) {
        final isLightSheet = Theme.of(context).brightness == Brightness.light;
        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
          child: Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(ctx).size.height * 0.6,
            ),
            decoration: BoxDecoration(
              color: isLightSheet ? Colors.grey[100] : Colors.grey[900],
              borderRadius: BorderRadius.circular(28),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 12),
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey[400],
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 8),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
                    itemCount: sessions.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final s = sessions[index];
                      return ListTile(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        leading: Icon(
                          _getActivityIcon(s.activityType),
                          size: 36,
                        ),
                        title: Text(
                          s.activityType,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const SizedBox(height: 4),
                            Text(
                              '${(s.distanceMeters / 1000).toStringAsFixed(2)} km',
                            ),
                            Text(
                              DateFormat('d MMM, HH:mm').format(s.startTime),
                            ),
                          ],
                        ),
                        isThreeLine: true,
                        onTap: () => Navigator.pop(ctx, s),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (picked != null && mounted) {
      setState(() {
        _selectedSession = picked;
      });
      _buildActivityMapData(picked.routePoints);
    }
  }

  void _buildActivityMapData(String? routePoints) {
    try {
      final List<dynamic> pointsJson = jsonDecode(routePoints ?? '[]');
      final points =
          pointsJson
              .map(
                (p) => LatLng(
                  (p['lat'] as num).toDouble(),
                  (p['lng'] as num).toDouble(),
                ),
              )
              .toList();

      if (points.isEmpty) {
        setState(() {
          _activityPolylines = {};
          _activityCenter = const LatLng(-1.2921, 36.8219);
        });
        return;
      }

      setState(() {
        _activityPolylines = {
          Polyline(
            polylineId: const PolylineId('shared_activity_route'),
            color: Colors.teal,
            width: 5,
            points: points,
          ),
        };
        _activityCenter = points.last;
      });
    } catch (_) {
      setState(() {
        _activityPolylines = {};
        _activityCenter = const LatLng(-1.2921, 36.8219);
      });
    }
  }

  Future<void> _pickAndUploadImage() async {
    if (_isUploadingImage) return;

    final image = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 75,
    );
    if (image == null || _uid.isEmpty) return;

    setState(() => _isUploadingImage = true);

    try {
      final bytes = await image.readAsBytes();
      final path =
          'social_posts/$_uid/${DateTime.now().millisecondsSinceEpoch}.jpg';
      final ref = FirebaseStorage.instance.ref().child(path);
      await ref.putData(bytes);
      final url = await ref.getDownloadURL();

      if (!mounted) return;
      setState(() {
        _imageBytes = bytes;
        _imageUrl = url;
      });
    } finally {
      if (mounted) {
        setState(() => _isUploadingImage = false);
      }
    }
  }

  Future<void> _publish() async {
    if (_uid.isEmpty || _isPosting) return;
    final content = _contentCtrl.text.trim();

    if (content.isEmpty && _selectedSession == null) {
      NotificationService.showTopFlushbar(
        'Write something or attach a live session.',
      );
      return;
    }

    setState(() => _isPosting = true);

    try {
      final postDoc =
          FirebaseFirestore.instance.collection('socialPosts').doc();
      final postId = postDoc.id;

      final postPayload = <String, dynamic>{
        'authorId': _uid,
        'content': content,
        'type': _selectedSession == null ? 'update' : 'sessionShare',
        'createdAt': DateTime.now().millisecondsSinceEpoch,
        'likeCount': 0,
        'commentCount': 0,
      };

      if (_imageUrl != null && _imageUrl!.isNotEmpty) {
        postPayload['imageUrl'] = _imageUrl;
      }

      if (_selectedSession != null) {
        postPayload['sharedSession'] = _selectedSession!.toMap();
      }

      if (_postToGroup && _selectedGroup != null) {
        postPayload['groupId'] = _selectedGroup!.id;
      }

      await postDoc.set(postPayload);

      if (_postToGroup && _selectedGroup != null) {
        await _fs
            .collection('groupFeed')
            .doc('${_selectedGroup!.id}_$postId')
            .set({
              'groupId': _selectedGroup!.id,
              'postId': postId,
              'authorId': _uid,
              'createdAt': DateTime.now().millisecondsSinceEpoch,
            });
      }

      if (!mounted) return;
      Navigator.pop(context, true);
    } finally {
      if (mounted) {
        setState(() => _isPosting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final themeColor = isLight ? Colors.teal[900] : Colors.teal[100];
    final cardColor = isLight ? Colors.grey[100] : Colors.grey[900];

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios, color: themeColor!),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: null,
        centerTitle: true,
        toolbarHeight: 72,
        actions: [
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
          const SizedBox(width: 16),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 120),
        children: [
          Center(
            child: Text(
              'New Post',
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: themeColor,
              ),
            ),
          ),
          const SizedBox(height: 24),
          Container(
            height: 184,
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(24),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: _pickAndUploadImage,
                  child:
                      _isUploadingImage
                          ? const Center(child: CircularProgressIndicator())
                          : (_imageBytes != null
                              ? Image.memory(
                                _imageBytes!,
                                fit: BoxFit.cover,
                                width: double.infinity,
                                height: double.infinity,
                              )
                              : Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Symbols.add_a_photo,
                                      color: themeColor,
                                      size: 32,
                                    ),
                                    const SizedBox(height: 10),
                                    const Text(''),
                                  ],
                                ),
                              )),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      _selectedSession == null
                          ? 'Activity'
                          : _selectedSession!.activityType,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: _pickSession,
                      child: const Text('Select'),
                    ),
                  ],
                ),
                if (_selectedSession == null)
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Text(''),
                  )
                else ...[
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 184,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child:
                          _activityPolylines.isEmpty
                              ? Container(
                                color:
                                    isLight
                                        ? Colors.grey[200]
                                        : Colors.grey[800],
                                child: const Center(
                                  child: Text('Route preview unavailable'),
                                ),
                              )
                              : GoogleMap(
                                initialCameraPosition: CameraPosition(
                                  target: _activityCenter,
                                  zoom: 14,
                                ),
                                polylines: _activityPolylines,
                                zoomControlsEnabled: false,
                                scrollGesturesEnabled: false,
                                rotateGesturesEnabled: false,
                                tiltGesturesEnabled: false,
                                myLocationButtonEnabled: false,
                              ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _activityStatTile(
                          context,
                          label: 'Distance',
                          value:
                              '${(_selectedSession!.distanceMeters / 1000).toStringAsFixed(2)} km',
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _activityStatTile(
                          context,
                          label: 'Duration',
                          value: _formatDuration(
                            _selectedSession!.durationSeconds,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _activityStatTile(
                          context,
                          label: 'Steps',
                          value: '${_selectedSession!.steps}',
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _activityStatTile(
                          context,
                          label: 'Calories',
                          value: '${_selectedSession!.calories} kcal',
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(24),
            ),
            child: TextField(
              controller: _contentCtrl,
              maxLines: 5,
              minLines: 3,
              style: const TextStyle(decorationThickness: 0),
              decoration: const InputDecoration(
                hintText: "Caption...",
                border: InputBorder.none,
                focusedBorder: InputBorder.none,
                enabledBorder: InputBorder.none,
                errorBorder: InputBorder.none,
                disabledBorder: InputBorder.none,
                contentPadding: EdgeInsets.zero,
                isDense: true,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color:
                  _postToGroup
                      ? (cardColor == Colors.grey[100]
                          ? Colors.teal.withOpacity(0.1)
                          : Colors.teal.withOpacity(0.15))
                      : cardColor,
              borderRadius: BorderRadius.circular(24),
            ),
            child: SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Post to Group',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
              ),
              value: _postToGroup,
              activeColor: themeColor,
              activeTrackColor: (isLight ? Colors.teal[900] : Colors.teal[100])
                  ?.withOpacity(0.3),
              onChanged: (v) {
                setState(() {
                  _postToGroup = v;
                  if (!v) {
                    _selectedGroup = null;
                    _groupSearchCtrl.clear();
                  }
                });
              },
            ),
          ),
          if (_postToGroup) ...[
            const SizedBox(height: 8),
            FutureBuilder<List<_GroupOption>>(
              future: _groupsFuture,
              builder: (context, snapshot) {
                final groups = snapshot.data ?? const <_GroupOption>[];
                final query = _groupSearchCtrl.text.trim().toLowerCase();
                final filtered =
                    groups
                        .where((g) => g.name.toLowerCase().contains(query))
                        .toList();

                return Column(
                  children: [
                    TextField(
                      controller: _groupSearchCtrl,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        hintText: 'Search group',
                        filled: true,
                        fillColor:
                            isLight ? Colors.grey[100] : Colors.grey[900],
                        hintStyle: TextStyle(color: Colors.grey[600]),
                        prefixIcon: Icon(Icons.search, color: themeColor),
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
                    ),
                    if (_selectedGroup != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Chip(
                            backgroundColor:
                                isLight
                                    ? Colors.teal[50]
                                    : Colors.teal.withOpacity(0.2),
                            label: Text(
                              'Selected: ${_selectedGroup!.name}',
                              style: TextStyle(color: themeColor),
                            ),
                            onDeleted: () {
                              setState(() {
                                _selectedGroup = null;
                                _groupSearchCtrl.clear();
                              });
                            },
                          ),
                        ),
                      ),
                    if (_selectedGroup == null)
                      Container(
                        constraints: const BoxConstraints(maxHeight: 180),
                        margin: const EdgeInsets.only(top: 8),
                        decoration: BoxDecoration(
                          color: cardColor,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: Colors.grey.shade300),
                        ),
                        child: ListView.builder(
                          shrinkWrap: true,
                          itemCount: filtered.length,
                          itemBuilder: (_, index) {
                            final g = filtered[index];
                            return ListTile(
                              title: Text(g.name),
                              onTap: () {
                                setState(() {
                                  _selectedGroup = g;
                                  _groupSearchCtrl.text = g.name;
                                });
                              },
                            );
                          },
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
          // const SizedBox(height: 8),
          // FutureBuilder<List<_LiveSessionOption>>(
          //   future: _sessionsFuture,
          //   builder: (context, snapshot) {
          //     if (snapshot.connectionState == ConnectionState.waiting) {
          //       return const SizedBox.shrink();
          //     }
          //     final count = snapshot.data?.length ?? 0;
          //     return Text(
          //       count == 0
          //           ? 'No saved live sessions found yet.'
          //           : '$count live sessions available to share.',
          //       style: TextStyle(fontSize: 12, color: Colors.grey[600]),
          //     );
          //   },
          // ),
        ],
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: FloatingActionButton.extended(
          onPressed: _isPosting ? null : _publish,
          label:
              _isPosting
                  ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                  : const Text(
                    'Share',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
          backgroundColor: themeColor,
          foregroundColor: isLight ? Colors.white : Colors.black,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(48),
          ),
        ),
      ),
    );
  }

  Widget _activityStatTile(
    BuildContext context, {
    required String label,
    required String value,
  }) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: isLight ? Colors.grey[700] : Colors.grey[300],
            ),
          ),
          const SizedBox(height: 2),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }

  String _formatDuration(int seconds) {
    final h = seconds ~/ 3600;
    final m = (seconds % 3600) ~/ 60;
    final s = seconds % 60;
    if (h > 0) return '${h}h ${m}m ${s}s';
    return '${m}m ${s}s';
  }

  IconData _getActivityIcon(String type) {
    final t = type.toLowerCase();
    if (t.contains('run')) return Symbols.directions_run;
    if (t.contains('walk')) return Symbols.directions_walk;
    if (t.contains('bike') || t.contains('cycl') || t.contains('ride')) {
      return Symbols.directions_bike;
    }
    if (t.contains('swim')) return Symbols.pool;
    if (t.contains('hike')) return Symbols.hiking;
    return Symbols.fitness_center;
  }
}

class _LiveSessionOption {
  final String id;
  final String activityType;
  final int steps;
  final int calories;
  final double distanceMeters;
  final int durationSeconds;
  final DateTime startTime;
  final DateTime endTime;
  final String? routePoints;

  const _LiveSessionOption({
    required this.id,
    required this.activityType,
    required this.steps,
    required this.calories,
    required this.distanceMeters,
    required this.durationSeconds,
    required this.startTime,
    required this.endTime,
    this.routePoints,
  });

  factory _LiveSessionOption.fromMap(String id, Map<String, dynamic> map) {
    DateTime parseDate(dynamic v) {
      if (v is String) {
        return DateTime.tryParse(v) ?? DateTime.fromMillisecondsSinceEpoch(0);
      }
      if (v is int) {
        return DateTime.fromMillisecondsSinceEpoch(v);
      }
      return DateTime.fromMillisecondsSinceEpoch(0);
    }

    return _LiveSessionOption(
      id: id,
      activityType: (map['activityType'] ?? 'Workout').toString(),
      steps: (map['steps'] as num?)?.toInt() ?? 0,
      calories: (map['calories'] as num?)?.toInt() ?? 0,
      distanceMeters: (map['distanceMeters'] as num?)?.toDouble() ?? 0,
      durationSeconds: (map['durationSeconds'] as num?)?.toInt() ?? 0,
      startTime: parseDate(map['startTime']),
      endTime: parseDate(map['endTime']),
      routePoints: map['routePoints']?.toString(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'activityType': activityType,
      'steps': steps,
      'calories': calories,
      'distanceMeters': distanceMeters,
      'durationSeconds': durationSeconds,
      'startTime': startTime.toIso8601String(),
      'endTime': endTime.toIso8601String(),
      'routePoints': routePoints,
    };
  }
}

class _GroupOption {
  final String id;
  final String name;

  const _GroupOption({required this.id, required this.name});
}
