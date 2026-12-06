import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../../services/local_db.dart';
//import '../user_home.dart';
import '../../services/theme_notifier.dart';

class ActivitySummaryPage extends StatefulWidget {
  final LiveSessionData session;

  const ActivitySummaryPage({super.key, required this.session});

  @override
  State<ActivitySummaryPage> createState() => _ActivitySummaryPageState();
}

class _ActivitySummaryPageState extends State<ActivitySummaryPage> {
  late Set<Polyline> _polylines;
  late LatLng _center;
  GoogleMapController? _mapController;
  late final bool isLight;
  late final Color cardColor;

  @override
  void initState() {
    super.initState();
    _parseRoute();
  }

  void _parseRoute() {
    final List<dynamic> pointsJson = jsonDecode(
      widget.session.routePoints ?? '[]',
    );
    final List<LatLng> points =
        pointsJson.map((p) => LatLng(p['lat'], p['lng'])).toList();

    _polylines = {
      Polyline(
        polylineId: const PolylineId('summary_route'),
        color: Colors.teal,
        width: 5,
        points: points,
      ),
    };

    if (points.isNotEmpty) {
      _center = points.last;
    } else {
      _center = const LatLng(-1.2921, 36.8219);
    }
  }

  void _onMapCreated(GoogleMapController controller) {
    _mapController = controller;
    if (_polylines.isNotEmpty && _polylines.first.points.isNotEmpty) {
      // Fit bounds to route
      final points = _polylines.first.points;
      double minLat = points.first.latitude;
      double maxLat = points.first.latitude;
      double minLng = points.first.longitude;
      double maxLng = points.first.longitude;

      for (var p in points) {
        if (p.latitude < minLat) minLat = p.latitude;
        if (p.latitude > maxLat) maxLat = p.latitude;
        if (p.longitude < minLng) minLng = p.longitude;
        if (p.longitude > maxLng) maxLng = p.longitude;
      }

      Future.delayed(const Duration(milliseconds: 500), () {
        try {
          _mapController?.animateCamera(
            CameraUpdate.newLatLngBounds(
              LatLngBounds(
                southwest: LatLng(minLat, minLng),
                northeast: LatLng(maxLat, maxLng),
              ),
              50.0, // padding
            ),
          );
        } catch (e) {
          // Map might not be ready
        }
      });
    }
  }

  String _formatDuration(int seconds) {
    final int h = seconds ~/ 3600;
    final int m = (seconds % 3600) ~/ 60;
    final int s = seconds % 60;
    if (h > 0) {
      return '${h}h ${m}m ${s}s';
    }
    return '${m}m ${s}s';
  }

  String _calculatePace() {
    final double distKm = widget.session.distanceMeters / 1000.0;
    if (distKm <= 0) return '-';

    final double minutes = widget.session.durationSeconds / 60.0;
    final double pace = minutes / distKm;

    final int paceMin = pace.floor();
    final int paceSec = ((pace - paceMin) * 60).round();
    return '$paceMin\'${paceSec.toString().padLeft(2, '0')}" /km';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 72,
        //title: Text('${widget.session.activityType.value} '),
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_ios,
            color:
                Theme.of(context).brightness == Brightness.light
                    ? Colors.teal[900]
                    : Colors.teal[100],
          ),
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
                    color:
                        Theme.of(context).brightness == Brightness.light
                            ? Colors.teal[900]
                            : Colors.teal[100],
                  ),
                  onPressed: () => ThemeNotifier.toggleTheme(),
                ),
          ),
          const SizedBox(width: 16),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            Text(
              widget.session.activityType,
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.bold,
                color:
                    Theme.of(context).brightness == Brightness.light
                        ? Colors.teal[900]
                        : Colors.teal[100],
              ),
            ),
            const SizedBox(height: 16),
            // Map Summary
            SizedBox(
              height: 300,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: GoogleMap(
                  initialCameraPosition: CameraPosition(
                    target: _center,
                    zoom: 14,
                  ),
                  onMapCreated: _onMapCreated,
                  polylines: _polylines,
                  zoomControlsEnabled: false,
                  scrollGesturesEnabled: false,
                  rotateGesturesEnabled: false,
                  tiltGesturesEnabled: false,
                  myLocationButtonEnabled: false,
                ),
              ),
            ),
            const SizedBox(height: 16),

            Card(
              elevation: 0,
              color:
                  Theme.of(context).brightness == Brightness.light
                      ? Colors.grey[100]
                      : Colors.grey[900],
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 8),

                    // Stats list
                    Column(
                      children: [
                        _SummaryStatRow(
                          icon: Symbols.distance,
                          label: 'Distance',
                          value:
                              '${(widget.session.distanceMeters / 1000).toStringAsFixed(2)} km',
                        ),
                        _SummaryStatRow(
                          icon: Symbols.schedule,
                          label: 'Duration',
                          value: _formatDuration(
                            widget.session.durationSeconds,
                          ),
                        ),
                        if (widget.session.activityType != 'Ride')
                          _SummaryStatRow(
                            icon: Symbols.footprint,
                            label: 'Steps',
                            value: '${widget.session.steps}',
                          ),
                        _SummaryStatRow(
                          icon: Symbols.speed,
                          label: 'Avg Pace',
                          value: _calculatePace(),
                        ),
                        _SummaryStatRow(
                          icon: Symbols.local_fire_department,
                          label: 'Calories',
                          value: '${widget.session.calories} kcal',
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryStatRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _SummaryStatRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final Color labelColor = Colors.grey[600]!;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Icon(icon, color: labelColor, size: 20),
          const SizedBox(width: 10),
          Text(
            label,
            style: TextStyle(
              fontSize: 15,
              color: labelColor,
              fontWeight: FontWeight.w500,
            ),
          ),
          const Spacer(),
          Text(
            value,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }
}
