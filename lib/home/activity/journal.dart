import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../../services/local_db.dart';
import '../../services/theme_notifier.dart';
import 'activity_summary.dart';

class JournalPage extends StatefulWidget {
  const JournalPage({super.key});

  @override
  State<JournalPage> createState() => _JournalPageState();
}

class _JournalPageState extends State<JournalPage> {
  late Future<List<LiveSessionData>> _sessionsFuture;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    _sessionsFuture = LocalDB.instance.getLiveSessions(uid).then((map) {
      final list = map.values.toList();
      // Newest first — sort by startTime descending
      list.sort((a, b) {
        final aStart = _parseTime(a.startTime);
        final bStart = _parseTime(b.startTime);
        return bStart.compareTo(aStart);
      });
      return list;
    });
  }

  DateTime _parseTime(String t) {
    try {
      return DateTime.parse(t);
    } catch (_) {
      return DateTime.fromMillisecondsSinceEpoch(0);
    }
  }

  String _formatDistance(double meters) {
    if (meters >= 1000) {
      return '${(meters / 1000).toStringAsFixed(2)} km';
    }
    return '${meters.toInt()} m';
  }

  String _sectionHeader(String date) {
    // date is 'yyyy-MM-dd'
    try {
      final d = DateTime.parse(date);
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final yesterday = today.subtract(const Duration(days: 1));
      final sessionDay = DateTime(d.year, d.month, d.day);
      if (sessionDay == today) return 'Today';
      if (sessionDay == yesterday) return 'Yesterday';
      return DateFormat('EEEE, d MMMM yyyy').format(d);
    } catch (_) {
      return date;
    }
  }

  IconData _activityIcon(String type) {
    final t = type.toLowerCase();
    if (t.contains('run')) return Symbols.directions_run;
    if (t.contains('walk')) return Symbols.directions_walk;
    if (t.contains('bike') || t.contains('cycl') || t.contains('ride'))
      return Symbols.directions_bike;
    if (t.contains('swim')) return Symbols.pool;
    if (t.contains('hike')) return Symbols.hiking;
    if (t.contains('yoga')) return Symbols.self_improvement;
    if (t.contains('strength') || t.contains('weight'))
      return Symbols.fitness_center;
    return Symbols.fitness_center;
  }

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final themeColor = isLight ? Colors.teal[900]! : Colors.teal[100]!;

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 72,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios, color: themeColor),
          onPressed: () => Navigator.of(context).pop(),
        ),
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
                  onPressed: ThemeNotifier.toggleTheme,
                ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 4),
              child: Text(
                'Journal',
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: themeColor,
                ),
              ),
            ),
          ),
          Expanded(
            child: FutureBuilder<List<LiveSessionData>>(
              future: _sessionsFuture,
              builder: (context, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return _JournalSkeleton(isLight: isLight);
                }
                final sessions = snap.data ?? [];
                if (sessions.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Symbols.history,
                          size: 72,
                          color: Colors.grey[300],
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'No activities yet',
                          style: TextStyle(
                            color: Colors.grey[500],
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Complete a live session to see it here.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.grey[400],
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  );
                }

                // Group sessions by date
                final Map<String, List<LiveSessionData>> grouped = {};
                for (final s in sessions) {
                  grouped.putIfAbsent(s.date, () => []).add(s);
                }
                // Sort dates newest first
                final sortedDates =
                    grouped.keys.toList()..sort((a, b) => b.compareTo(a));

                return RefreshIndicator(
                  color: themeColor,
                  onRefresh: () async {
                    setState(_load);
                    await _sessionsFuture;
                  },
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                    itemCount: sortedDates.fold<int>(
                      0,
                      (sum, d) => sum + 1 + (grouped[d]?.length ?? 0),
                    ),
                    itemBuilder: (context, idx) {
                      // Flatten: header + sessions for each date
                      int cursor = 0;
                      for (final date in sortedDates) {
                        final daySessions = grouped[date]!;
                        if (idx == cursor) {
                          // Date header
                          return Padding(
                            padding: const EdgeInsets.fromLTRB(24, 20, 4, 8),
                            child: Text(
                              _sectionHeader(date),
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: Colors.grey[500],
                                letterSpacing: 0.5,
                              ),
                            ),
                          );
                        }
                        cursor++;
                        if (idx < cursor + daySessions.length) {
                          final s = daySessions[idx - cursor];
                          return _SessionCard(
                            session: s,
                            themeColor: themeColor,
                            formatDistance: _formatDistance,
                            activityIcon: _activityIcon,
                          );
                        }
                        cursor += daySessions.length;
                      }
                      return const SizedBox.shrink();
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Session card ─────────────────────────────────────────────────────────────

class _SessionCard extends StatelessWidget {
  final LiveSessionData session;
  final Color themeColor;
  final String Function(double) formatDistance;
  final IconData Function(String) activityIcon;

  const _SessionCard({
    required this.session,
    required this.themeColor,
    required this.formatDistance,
    required this.activityIcon,
  });

  String _timeLabel() {
    try {
      final dt = DateTime.parse(session.startTime);
      return DateFormat('h:mm a').format(dt);
    } catch (_) {
      return session.startTime;
    }
  }

  String _activityTitle() {
    int hour;
    try {
      hour = DateTime.parse(session.startTime).hour;
    } catch (_) {
      return session.activityType;
    }
    final String tod;
    if (hour >= 5 && hour < 12) {
      tod = 'Morning';
    } else if (hour >= 12 && hour < 17) {
      tod = 'Afternoon';
    } else if (hour >= 17 && hour < 21) {
      tod = 'Evening';
    } else {
      tod = 'Night';
    }
    return '$tod ${session.activityType}';
  }

  @override
  Widget build(BuildContext context) {
    final grey = Colors.grey[500]!;
    return ListTile(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
      onTap:
          () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => ActivitySummaryPage(session: session),
            ),
          ),
      leading: _MiniMapAvatar(
        routePoints: session.routePoints,
        fallbackColor: themeColor,
        fallbackIcon: activityIcon(session.activityType),
      ),
      title: Text(
        _activityTitle(),
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 3),
        child: Wrap(
          spacing: 10,
          runSpacing: 2,
          children: [
            _Chip(icon: Symbols.schedule, label: _timeLabel(), color: grey),
            if (session.steps > 0)
              _Chip(
                icon: Symbols.footprint,
                label: NumberFormat('#,###').format(session.steps),
                color: grey,
              ),
            if (session.calories > 0)
              _Chip(
                icon: Symbols.local_fire_department,
                label: '${session.calories} kcal',
                color: grey,
              ),
            if (session.distanceMeters > 0)
              _Chip(
                icon: Symbols.route,
                label: formatDistance(session.distanceMeters),
                color: grey,
              ),
          ],
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  const _Chip({required this.icon, required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: color),
        const SizedBox(width: 3),
        Text(label, style: TextStyle(fontSize: 12, color: color)),
      ],
    );
  }
}

// ─── Mini map avatar ─────────────────────────────────────────────────────────

class _MiniMapAvatar extends StatefulWidget {
  final dynamic routePoints;
  final Color fallbackColor;
  final IconData fallbackIcon;

  const _MiniMapAvatar({
    required this.routePoints,
    required this.fallbackColor,
    required this.fallbackIcon,
  });

  @override
  State<_MiniMapAvatar> createState() => _MiniMapAvatarState();
}

class _MiniMapAvatarState extends State<_MiniMapAvatar> {
  late final List<LatLng> _points;
  late final LatLng _center;
  late final double _zoom;
  LatLngBounds? _bounds;
  GoogleMapController? _mapController;

  @override
  void initState() {
    super.initState();
    _parseRoute();
  }

  void _parseRoute() {
    try {
      final raw = widget.routePoints;
      final List<dynamic> json;
      if (raw is String) {
        json = jsonDecode(raw) as List<dynamic>;
      } else if (raw is List) {
        json = raw;
      } else {
        json = [];
      }
      _points =
          json
              .map(
                (p) => LatLng(
                  (p['lat'] as num).toDouble(),
                  (p['lng'] as num).toDouble(),
                ),
              )
              .toList();
    } catch (_) {
      _points = [];
    }

    if (_points.isEmpty) {
      _center = const LatLng(-1.2921, 36.8219);
      _zoom = 12;
    } else {
      final lats = _points.map((p) => p.latitude).toList();
      final lngs = _points.map((p) => p.longitude).toList();
      final minLat = lats.reduce(math.min);
      final maxLat = lats.reduce(math.max);
      final minLng = lngs.reduce(math.min);
      final maxLng = lngs.reduce(math.max);
      _center = LatLng((minLat + maxLat) / 2, (minLng + maxLng) / 2);
      final latSpan = maxLat - minLat;
      final lngSpan = maxLng - minLng;
      // Calculate zoom so the bounding box fills ~80% of the 56px circle.
      // At zoom z: a 256px tile covers 360° lng / 180° lat.
      // Solve for z: 45px = 256 * 2^z * span / 360  →  z = log2(45*360 / 256*span)
      const target = 45.0;
      const tile = 256.0;
      double zoom = 20.0;
      if (lngSpan > 0) {
        zoom = math.min(
          zoom,
          math.log(target * 360 / (tile * lngSpan)) / math.ln2,
        );
      }
      if (latSpan > 0) {
        zoom = math.min(
          zoom,
          math.log(target * 180 / (tile * latSpan)) / math.ln2,
        );
      }
      _zoom = zoom.clamp(1.0, 20.0);
      _bounds = LatLngBounds(
        southwest: LatLng(minLat, minLng),
        northeast: LatLng(maxLat, maxLng),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    // On web, GoogleMap thumbnails don't render correctly — use the icon fallback.
    if (kIsWeb || _points.isEmpty) {
      return CircleAvatar(
        radius: 28,
        backgroundColor: widget.fallbackColor.withOpacity(0.12),
        child: Icon(widget.fallbackIcon, color: widget.fallbackColor, size: 24),
      );
    }
    return ClipOval(
      child: SizedBox(
        width: 56,
        height: 56,
        child: AbsorbPointer(
          child: GoogleMap(
            initialCameraPosition: CameraPosition(target: _center, zoom: _zoom),
            onMapCreated: (ctrl) {
              _mapController = ctrl;
              final b = _bounds;
              if (b != null) {
                // liteModeEnabled only works on Android; on web/iOS we must
                // explicitly move the camera after the map has initialised.
                Future.delayed(const Duration(milliseconds: 150), () {
                  if (mounted) {
                    _mapController?.moveCamera(
                      CameraUpdate.newLatLngBounds(b, 2),
                    );
                  }
                });
              }
            },
            liteModeEnabled: true,
            zoomControlsEnabled: false,
            myLocationButtonEnabled: false,
            scrollGesturesEnabled: false,
            zoomGesturesEnabled: false,
            rotateGesturesEnabled: false,
            tiltGesturesEnabled: false,
            mapToolbarEnabled: false,
            polylines: {
              Polyline(
                polylineId: const PolylineId('route'),
                color: Colors.teal,
                width: 3,
                points: _points,
              ),
            },
          ),
        ),
      ),
    );
  }
}

// ─── Skeleton loader ──────────────────────────────────────────────────────────

class _JournalSkeleton extends StatefulWidget {
  final bool isLight;
  const _JournalSkeleton({required this.isLight});

  @override
  State<_JournalSkeleton> createState() => _JournalSkeletonState();
}

class _JournalSkeletonState extends State<_JournalSkeleton>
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

  Widget _box(double? w, double h, Color c, {double r = 8}) => Container(
    width: w,
    height: h,
    decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(r)),
  );

  @override
  Widget build(BuildContext context) {
    final base = widget.isLight ? Colors.grey[300]! : Colors.grey[800]!;
    return AnimatedBuilder(
      animation: _anim,
      builder: (_, __) {
        final c = base.withOpacity(_anim.value + 0.3);
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            // Two date groups
            ...List.generate(
              2,
              (_) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
                    child: _box(120, 14, c),
                  ),
                  ...List.generate(
                    3,
                    (__) => Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 4,
                      ),
                      child: Row(
                        children: [
                          _box(56, 56, c, r: 28),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _box(120, 14, c),
                                const SizedBox(height: 8),
                                _box(200, 11, c),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
