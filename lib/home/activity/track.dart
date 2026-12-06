import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:uuid/uuid.dart';
import 'package:pedometer/pedometer.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../services/local_db.dart';
import '../../services/notification_service.dart';
import '../../services/theme_notifier.dart';
import 'activity_summary.dart';

class TrackPage extends StatefulWidget {
  const TrackPage({super.key});

  @override
  State<TrackPage> createState() => _TrackPageState();
}

class _TrackPageState extends State<TrackPage> {
  // State
  bool _isSelectionMode = true;
  bool _isCountingDown = false;
  bool _isPaused = false;
  int _countdownValue = 5;

  // Data
  String? _selectedActivity;
  DateTime? _startTime;
  Timer? _timer;
  int _durationSeconds = 0;
  double _distanceMeters = 0.0;
  int _steps = 0;
  List<LatLng> _routePoints = [];

  // Map & Location
  GoogleMapController? _mapController;
  StreamSubscription<StepCount>? _stepCountStream;
  int _initialStepCount = -1;
  StreamSubscription<Position>? _positionStream;
  LatLng _currentLocation = const LatLng(-1.2921, 36.8219); // Default Nairobi
  final Set<Polyline> _polylines = {};

  @override
  void initState() {
    super.initState();
    _initLocation();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _positionStream?.cancel();
    _stepCountStream?.cancel();
    NotificationService.cancelTrackingNotification();
    super.dispose();
  }

  Future<void> _initLocation() async {
    bool serviceEnabled;
    LocationPermission permission;

    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return;

    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) return;
    }

    Position position = await Geolocator.getCurrentPosition();
    setState(() {
      _currentLocation = LatLng(position.latitude, position.longitude);
    });
    _mapController?.animateCamera(
      CameraUpdate.newLatLngZoom(_currentLocation, 16),
    );

    // Listen for live location updates even when not tracking to keep map centered
    Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 5,
      ),
    ).listen((Position position) {
      if (mounted) {
        final newLatLng = LatLng(position.latitude, position.longitude);
        setState(() {
          _currentLocation = newLatLng;
        });
        if (!_isSelectionMode && !_isPaused) {
          _mapController?.animateCamera(CameraUpdate.newLatLng(newLatLng));
        }
      }
    });
  }

  Future<void> _getCurrentLocation() async {
    Position position = await Geolocator.getCurrentPosition();
    final newLatLng = LatLng(position.latitude, position.longitude);
    setState(() {
      _currentLocation = newLatLng;
    });
    _mapController?.animateCamera(CameraUpdate.newLatLngZoom(newLatLng, 16));
  }

  Future<bool> _ensureTrackingNotificationPermission() async {
    if (kIsWeb || !Platform.isAndroid) return true;

    final status = await Permission.notification.status;
    if (status.isGranted) return true;

    final result = await Permission.notification.request();
    return result.isGranted;
  }

  Future<void> _startActivity(String activityType) async {
    final hasNotificationPermission =
        await _ensureTrackingNotificationPermission();
    if (!hasNotificationPermission) {
      if (!mounted) return;
      await NotificationService.showTopFlushbar(
        'Enable notifications to show live tracking in the notification drawer and lock screen.',
      );
      return;
    }

    setState(() {
      _selectedActivity = activityType;
      _isSelectionMode = false;
      _isCountingDown = true;
      _countdownValue = 5;
    });

    await NotificationService.showTrackingNotification(activityType);

    Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() {
        if (_countdownValue > 1) {
          _countdownValue--;
        } else {
          timer.cancel();
          _beginTracking();
        }
      });
    });
  }

  void _beginTracking() {
    setState(() {
      _isCountingDown = false;
      _startTime = DateTime.now();
      _initPedometer();
    });

    // Start Timer
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!_isPaused) {
        setState(() {
          _durationSeconds++;
        });
      }
    });

    // Start Location Stream for tracking.
    // On Android, AndroidSettings with ForegroundNotificationConfig starts a
    // foreground service that keeps GPS alive when the screen is locked and
    // shows a live notification for the duration of the activity.
    final LocationSettings locationSettings;
    if (kIsWeb) {
      locationSettings = const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 5,
      );
    } else if (Platform.isAndroid) {
      locationSettings = AndroidSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 5,
        foregroundNotificationConfig: ForegroundNotificationConfig(
          notificationTitle:
              'MaishaFiti — ${_selectedActivity ?? 'Activity'} in progress',
          notificationText: 'Your route and stats are being recorded.',
          enableWakeLock: true,
          setOngoing: true,
        ),
      );
    } else {
      locationSettings = const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 5,
      );
    }

    _positionStream = Geolocator.getPositionStream(
      locationSettings: locationSettings,
    ).listen((Position position) {
      if (_isPaused) return;

      final newLatLng = LatLng(position.latitude, position.longitude);

      // Calculate distance
      if (_routePoints.isNotEmpty) {
        final double dist = Geolocator.distanceBetween(
          _routePoints.last.latitude,
          _routePoints.last.longitude,
          position.latitude,
          position.longitude,
        );
        _distanceMeters += dist;

        // Estimate steps on Web or if pedometer fails
        if ((kIsWeb || _stepCountStream == null) &&
            _selectedActivity != 'Ride') {
          // Avg stride length: Run (~1.0m), Walk/Hike (~0.762m)
          final double stride = _selectedActivity == 'Run' ? 1.0 : 0.762;
          _steps += (dist / stride).round();
        }
      }

      setState(() {
        _currentLocation = newLatLng;
        _routePoints.add(newLatLng);
        _polylines.add(
          Polyline(
            polylineId: const PolylineId('route'),
            color: Colors.teal.shade900,
            width: 5,
            points: _routePoints,
          ),
        );
      });

      _mapController?.animateCamera(CameraUpdate.newLatLng(newLatLng));
    });
  }

  Future<void> _initPedometer() async {
    // Pedometer and Activity Recognition are not supported on Web
    if (kIsWeb) return;

    if (await Permission.activityRecognition.request().isGranted) {
      _stepCountStream = Pedometer.stepCountStream.listen(
        _onStepCount,
        onError: (error) {
          NotificationService.showTopFlushbar(
            'Step sensor unavailable. Estimating steps from distance.',
          );
          // If error occurs, we fallback to GPS estimation in the location listener
          _stepCountStream = null;
        },
      );
    }
  }

  void _onStepCount(StepCount event) {
    if (_initialStepCount == -1) {
      _initialStepCount = event.steps;
    }
    setState(() {
      // Calculate steps taken during this session accurately using hardware sensor
      _steps = (event.steps - _initialStepCount).clamp(0, 999999);
    });
  }

  void _togglePause() {
    setState(() {
      _isPaused = !_isPaused;
    });
  }

  int _calculateCalories() {
    // MET (Metabolic Equivalent of Task) estimates
    double met = 3.5; // Default Walk
    if (_selectedActivity == 'Run') met = 9.8;
    if (_selectedActivity == 'Hike') met = 6.0;
    if (_selectedActivity == 'Ride') met = 7.5;

    // Formula: Calories = (MET * 3.5 * WeightInKg) / 200 * DurationInMinutes
    // Assuming average weight of 70kg for now if not available
    const double weightKg = 70.0;
    final double durationMin = _durationSeconds / 60.0;

    final double calories = (met * 3.5 * weightKg) / 200 * durationMin;
    return calories.toInt();
  }

  int _calculateFitiPoints() {
    // Calculate fitiPoints from steps: 30 fitiPoints per 10,000 steps goal
    // Formula: fitiPoints = (steps * 30) / 10000
    return (_steps * 30) ~/ 10000;
  }

  Future<void> _stopAndSave() async {
    _timer?.cancel();
    _positionStream?.cancel();
    _stepCountStream?.cancel();
    await NotificationService.cancelTrackingNotification();

    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      final endTime = DateTime.now();
      final session = LiveSessionData(
        id: const Uuid().v4(),
        userId: user.uid,
        date: endTime.toIso8601String().split('T').first,
        activityType: _selectedActivity!,
        startTime: _startTime!.toIso8601String(),
        endTime: endTime.toIso8601String(),
        durationSeconds: _durationSeconds,
        distanceMeters: _distanceMeters,
        steps: _steps,
        calories: _calculateCalories(),
        fitiPoints: _calculateFitiPoints(),
        routePoints: jsonEncode(
          _routePoints
              .map((e) => {'lat': e.latitude, 'lng': e.longitude})
              .toList(),
        ),
      );

      await LocalDB.instance.saveLiveSession(session);

      if (mounted) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => ActivitySummaryPage(session: session),
          ),
        );
      }
    }
  }

  String _formatDuration(int seconds) {
    final int h = seconds ~/ 3600;
    final int m = (seconds % 3600) ~/ 60;
    final int s = seconds % 60;
    if (h > 0) {
      return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
    }
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  String _calculatePace() {
    if (_distanceMeters < 10) return '--:--';
    final double km = _distanceMeters / 1000.0;
    final double minutes = _durationSeconds / 60.0;
    final double pace = minutes / km;

    final int paceMin = pace.floor();
    final int paceSec = ((pace - paceMin) * 60).round();
    return '$paceMin\'${paceSec.toString().padLeft(2, '0')}"';
  }

  @override
  Widget build(BuildContext context) {
    final bool isLight = Theme.of(context).brightness == Brightness.light;
    final Color cardColor = isLight ? Colors.grey[100]! : Colors.grey[900]!;
    final themeColor = isLight ? Colors.teal[900] : Colors.teal[100];

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios, color: themeColor!),
          onPressed: () => Navigator.of(context).pop(),
        ),
        toolbarHeight: 72,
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
                  onPressed: () => ThemeNotifier.toggleTheme(),
                ),
          ),
          const SizedBox(width: 16),
        ],
      ),
      body: Column(
        children: [
          // Map Section
          Expanded(
            flex: 3,
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: GoogleMap(
                      initialCameraPosition: CameraPosition(
                        target: _currentLocation,
                        zoom: 15,
                      ),
                      myLocationEnabled: true,
                      myLocationButtonEnabled: false,
                      zoomControlsEnabled: false,
                      polylines: _polylines,
                      buildingsEnabled: false,
                      style: jsonEncode([
                        {
                          "featureType": "poi",
                          "elementType": "labels",
                          "stylers": [
                            {"visibility": "off"},
                          ],
                        },
                      ]),
                      onMapCreated: (controller) => _mapController = controller,
                    ),
                  ),
                  Positioned(
                    bottom: 30,
                    left: 10,
                    child: FloatingActionButton(
                      heroTag: 'track_location_fab',
                      mini: true,
                      backgroundColor: themeColor,
                      foregroundColor: isLight ? Colors.white : Colors.black,
                      elevation: 0,
                      onPressed: _getCurrentLocation,
                      child: const Icon(Icons.my_location),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Controls & Stats Section
          Expanded(
            flex: 2,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(24),
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (_isSelectionMode) ...[
                    const Text(
                      'Choose Activity',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 24),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          _ActivityOption(
                            icon: Icons.directions_walk,
                            label: 'Walk',
                            onTap: () => _startActivity('Walk'),
                          ),
                          _ActivityOption(
                            icon: Icons.hiking,
                            label: 'Hike',
                            onTap: () => _startActivity('Hike'),
                          ),
                          _ActivityOption(
                            icon: Icons.directions_run,
                            label: 'Run',
                            onTap: () => _startActivity('Run'),
                          ),
                          _ActivityOption(
                            icon: Icons.directions_bike,
                            label: 'Ride',
                            onTap: () => _startActivity('Ride'),
                          ),
                        ],
                      ),
                    ),
                  ] else if (_isCountingDown) ...[
                    Stack(
                      alignment: Alignment.center,
                      children: [
                        SizedBox(
                          width: 120,
                          height: 120,
                          child: CircularProgressIndicator(
                            value: _countdownValue / 5,
                            strokeWidth: 8,
                            strokeCap: StrokeCap.round,
                            color:
                                Theme.of(context).brightness == Brightness.light
                                    ? Colors.teal[900]
                                    : Colors.teal[100],
                          ),
                        ),
                        Text(
                          '$_countdownValue',
                          style: TextStyle(
                            fontSize: 48,
                            fontWeight: FontWeight.bold,
                            color: isLight ? Colors.black : Colors.white,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    //const Text('Get Ready!'),
                  ] else ...[
                    // Stats Grid
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _StatItem(
                          label: 'Duration',
                          value: _formatDuration(_durationSeconds),
                        ),
                        _StatItem(
                          label: 'Distance (km)',
                          value: (_distanceMeters / 1000).toStringAsFixed(2),
                        ),
                        if (_selectedActivity != 'Ride')
                          _StatItem(label: 'Steps', value: '$_steps'),
                        _StatItem(label: 'Pace (/km)', value: _calculatePace()),
                      ],
                    ),
                    const SizedBox(height: 32),

                    // Controls
                    if (!_isPaused)
                      SizedBox(
                        width: 200,
                        height: 56,
                        child: FilledButton.icon(
                          onPressed: _togglePause,
                          icon: const Icon(Icons.pause),
                          label: const Text('PAUSE'),
                        ),
                      )
                    else
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          FilledButton(
                            onPressed: _togglePause,
                            style: FilledButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 48,
                                vertical: 20,
                              ),
                            ),
                            child: const Icon(Icons.play_arrow, size: 32),
                          ),
                          const SizedBox(width: 32),
                          FilledButton(
                            onPressed: _stopAndSave,
                            style: FilledButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 48,
                                vertical: 20,
                              ),
                              backgroundColor: Colors.red,
                            ),
                            child: const Icon(Icons.stop, size: 32),
                          ),
                        ],
                      ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ActivityOption extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _ActivityOption({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bool isLight = Theme.of(context).brightness == Brightness.light;
    final Color color = isLight ? Colors.teal[900]! : Colors.teal[100]!;

    return Column(
      children: [
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(50),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Icon(icon, size: 48, color: color),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          label,
          style: TextStyle(fontWeight: FontWeight.w600, color: color),
        ),
      ],
    );
  }
}

class _StatItem extends StatelessWidget {
  final String label;
  final String value;

  const _StatItem({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
        ),
        Text(label, style: TextStyle(color: Colors.grey[600], fontSize: 12)),
      ],
    );
  }
}
