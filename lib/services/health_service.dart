import 'package:health/health.dart';
import 'local_db.dart';
import 'notification_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';

class HealthSyncService {
  static final HealthSyncService instance = HealthSyncService._internal();
  factory HealthSyncService() => instance;
  HealthSyncService._internal();

  final Health _health = Health();

  static const List<HealthDataType> _stepTypes = [HealthDataType.STEPS];
  static const List<HealthDataType> _distanceTypes = [
    HealthDataType.DISTANCE_DELTA,
  ];
  static const List<HealthDataType> _workoutTypes = [HealthDataType.WORKOUT];
  static const List<HealthDataType> _energyTypes = [
    HealthDataType.ACTIVE_ENERGY_BURNED,
    HealthDataType.TOTAL_CALORIES_BURNED,
  ];

  Future<void> syncHealthData({bool requestPermissions = true}) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    try {
      // Check Health Connect status on Android
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        final status = await _health.getHealthConnectSdkStatus();
        if (status != HealthConnectSdkStatus.sdkAvailable) {
          await NotificationService.showTopFlushbar(
            'Health Connect is not available on this device.',
          );
          return;
        }
      }

      // Fetch data for the last 7 days to ensure history is filled
      final now = DateTime.now();
      final start = DateTime(
        now.year,
        now.month,
        now.day,
      ).subtract(const Duration(days: 7));

      final Map<String, Map<String, int>> dailyMetrics = {};

      if (await _ensurePermissions(
        _stepTypes,
        requestPermissions: requestPermissions,
      )) {
        await _syncSteps(start: start, end: now, dailyMetrics: dailyMetrics);
      }

      if (await _ensurePermissions(
        _distanceTypes,
        requestPermissions: requestPermissions,
      )) {
        final distanceData = await _health.getHealthDataFromTypes(
          startTime: start,
          endTime: now,
          types: _distanceTypes,
        );
        _mergeHealthData(distanceData, dailyMetrics);
      }

      if (await _ensurePermissions(
        _workoutTypes,
        requestPermissions: requestPermissions,
      )) {
        final workoutData = await _health.getHealthDataFromTypes(
          startTime: start,
          endTime: now,
          types: _workoutTypes,
        );
        _mergeHealthData(workoutData, dailyMetrics);
      }

      if (await _ensurePermissions(
        _energyTypes,
        requestPermissions: requestPermissions,
      )) {
        final energyData = await _health.getHealthDataFromTypes(
          startTime: start,
          endTime: now,
          types: _energyTypes,
        );
        _mergeHealthData(energyData, dailyMetrics);
      }

      // Calculate fitiPoints from steps (30 pts per 10,000 steps goal)
      _updateFitiPointsFromSteps(dailyMetrics);

      // Calculate calories from steps/distance if not provided by health sync
      _updateCaloriesFromActivity(dailyMetrics);

      // Update local database with synced metrics
      for (var entry in dailyMetrics.entries) {
        await LocalDB.instance.updateLogs(user.uid, entry.key, entry.value);
      }
    } catch (e) {
      await NotificationService.showTopFlushbar(
        'Could not sync health data right now. Please try again.',
      );
    }
  }

  Future<bool> _ensurePermissions(
    List<HealthDataType> types, {
    required bool requestPermissions,
  }) async {
    bool hasPermissions = await _health.hasPermissions(types) ?? false;

    if (!hasPermissions &&
        requestPermissions &&
        !kIsWeb &&
        defaultTargetPlatform == TargetPlatform.android) {
      await Permission.activityRecognition.request();
      await Permission.locationWhenInUse.request();
    }

    if (!hasPermissions && requestPermissions) {
      hasPermissions = await _health.requestAuthorization(types);
    }

    return hasPermissions;
  }

  Future<void> _syncSteps({
    required DateTime start,
    required DateTime end,
    required Map<String, Map<String, int>> dailyMetrics,
  }) async {
    DateTime dayStart = DateTime(start.year, start.month, start.day);

    while (dayStart.isBefore(end)) {
      final dayEnd = dayStart.add(const Duration(days: 1));
      final intervalEnd = dayEnd.isBefore(end) ? dayEnd : end;
      final steps = await _health.getTotalStepsInInterval(
        dayStart,
        intervalEnd,
      );

      if (steps != null) {
        _addMetric(dailyMetrics, _dateKey(dayStart), 'steps', steps);
      }

      dayStart = dayEnd;
    }
  }

  void _mergeHealthData(
    List<HealthDataPoint> healthData,
    Map<String, Map<String, int>> dailyMetrics,
  ) {
    for (final point in healthData) {
      final value = point.value;
      final dateKey = _dateKey(point.dateFrom);

      if (point.type == HealthDataType.DISTANCE_DELTA &&
          value is NumericHealthValue) {
        _addMetric(
          dailyMetrics,
          dateKey,
          'distanceMeters',
          value.numericValue.toInt(),
        );
      } else if (point.type == HealthDataType.WORKOUT &&
          value is WorkoutHealthValue) {
        final minutes = point.dateTo.difference(point.dateFrom).inMinutes;
        _addMetric(dailyMetrics, dateKey, 'moveMinutes', minutes);
        _addMetric(dailyMetrics, dateKey, 'workoutMinutes', minutes);
      } else if ((point.type == HealthDataType.ACTIVE_ENERGY_BURNED ||
              point.type == HealthDataType.TOTAL_CALORIES_BURNED) &&
          value is NumericHealthValue) {
        // Energy is returned in kcal
        _addMetric(
          dailyMetrics,
          dateKey,
          'calories',
          value.numericValue.toInt(),
        );
      }
    }
  }

  void _updateFitiPointsFromSteps(Map<String, Map<String, int>> dailyMetrics) {
    // Calculate fitiPoints from steps: 30 fitiPoints per 10,000 steps goal
    // Formula: fitiPoints = (steps * 30) / 10000
    for (var entry in dailyMetrics.entries) {
      final steps = entry.value['steps'] ?? 0;
      if (steps > 0) {
        final fitiPoints = (steps * 30) ~/ 10000;
        _addMetric(dailyMetrics, entry.key, 'fitiPoints', fitiPoints);
      }
    }
  }

  void _updateCaloriesFromActivity(Map<String, Map<String, int>> dailyMetrics) {
    for (var entry in dailyMetrics.entries) {
      final calories = entry.value['calories'] ?? 0;
      
      // If we didn't get calories directly from Health Data, calculate it
      // the same way it's done for live sessions (track.dart).
      if (calories == 0) {
        final steps = entry.value['steps'] ?? 0;
        final distance = entry.value['distanceMeters'] ?? 0;
        
        double durationMin = 0.0;
        if (steps > 0) {
          // Assume average walking cadence: ~100 steps per minute
          durationMin = steps / 100.0;
        } else if (distance > 0) {
          // Assume average walking speed: ~1.4 m/s (84 meters per minute)
          durationMin = distance / 84.0;
        }
        
        if (durationMin > 0) {
          // MET (Metabolic Equivalent of Task) estimates
          const double met = 3.5; // Default Walk
          
          // Formula: Calories = (MET * 3.5 * WeightInKg) / 200 * DurationInMinutes
          // Assuming average weight of 70kg for now if not available
          const double weightKg = 70.0;
          
          final double calculatedCalories = (met * 3.5 * weightKg) / 200 * durationMin;
          entry.value['calories'] = calculatedCalories.toInt();
        }
      }
    }
  }

  void _addMetric(
    Map<String, Map<String, int>> dailyMetrics,
    String dateKey,
    String metricKey,
    int value,
  ) {
    final metricsForDay = dailyMetrics.putIfAbsent(dateKey, () => {});
    metricsForDay[metricKey] = (metricsForDay[metricKey] ?? 0) + value;
  }

  String _dateKey(DateTime date) {
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  }
}
