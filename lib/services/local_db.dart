import 'package:firebase_auth/firebase_auth.dart' as auth;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

// --- Session Data Models ---

class LiveSessionData {
  final String id;
  final String userId;
  final String date;
  final String activityType;
  final int durationSeconds;
  final double distanceMeters;
  final int steps;
  final int calories;
  final int fitiPoints;
  final String startTime;
  final String endTime;
  final String? routePoints;

  LiveSessionData({
    required this.id,
    required this.userId,
    required this.date,
    required this.activityType,
    required this.durationSeconds,
    required this.distanceMeters,
    required this.steps,
    required this.calories,
    required this.fitiPoints,
    required this.startTime,
    required this.endTime,
    this.routePoints,
  });

  Map<String, dynamic> toMap() => {
    'id': id,
    'userId': userId,
    'date': date,
    'activityType': activityType,
    'durationSeconds': durationSeconds,
    'distanceMeters': distanceMeters,
    'steps': steps,
    'calories': calories,
    'fitiPoints': fitiPoints,
    'startTime': startTime,
    'endTime': endTime,
    'routePoints': routePoints,
  };
}

class LoggedSessionData {
  final String id;
  final String userId;
  final String date;
  final String activityType;
  final int durationSeconds;
  final double distanceMeters;
  final int steps;
  final int calories;
  final String startTime;
  final String endTime;

  LoggedSessionData({
    required this.id,
    required this.userId,
    required this.date,
    required this.activityType,
    required this.durationSeconds,
    required this.distanceMeters,
    required this.steps,
    required this.calories,
    required this.startTime,
    required this.endTime,
  });

  Map<String, dynamic> toMap() => {
    'id': id,
    'userId': userId,
    'date': date,
    'activityType': activityType,
    'durationSeconds': durationSeconds,
    'distanceMeters': distanceMeters,
    'steps': steps,
    'calories': calories,
    'startTime': startTime,
    'endTime': endTime,
  };
}

// --- Database Class ---
class LocalDB {
  static final LocalDB instance = LocalDB();
  static final ValueNotifier<int> updateCounter = ValueNotifier(0);

  /// Syncs data from Firebase to Local DB, or creates defaults if new.
  Future<void> syncUser(auth.User user) async {
    final String uid = user.uid;
    final userDoc =
        await FirebaseFirestore.instance.collection('users').doc(uid).get();

    final Map<String, int> defaultGoals = {
      'steps': 10000,
      'distanceMeters': 5000,
      'moveMinutes': 45,
      'workoutMinutes': 30,
      'mindfulnessMinutes': 15,
      'waterMl': 2500,
      'calories': 500,
      'fitiPoints': 30,
      'sleep': 480, // New sleep goal (8 hours)
    };

    if (!userDoc.exists) {
      await FirebaseFirestore.instance
          .collection('dailyGoals')
          .doc(uid)
          .set(defaultGoals);
    } else {
      // Backfill sleep goal for existing users if missing
      final goalsSnap =
          await FirebaseFirestore.instance
              .collection('dailyGoals')
              .doc(uid)
              .get();
      if (!goalsSnap.exists || goalsSnap.data()?['sleep'] == null) {
        await FirebaseFirestore.instance.collection('dailyGoals').doc(uid).set({
          'sleep': 480,
        }, SetOptions(merge: true));
      }
    }
  }

  Future<void> updateGoal(String userId, String key, int value) async {
    await FirebaseFirestore.instance.collection('dailyGoals').doc(userId).set({
      key: value,
    }, SetOptions(merge: true));
    updateCounter.value++;
  }

  Future<String?> getUserProfilePic(String userId) async {
    final doc =
        await FirebaseFirestore.instance.collection('users').doc(userId).get();
    return doc.data()?['profilePicUrl']?.toString();
  }

  Future<void> updateUserProfilePic(String userId, String url) async {
    final now = DateTime.now().toIso8601String();
    await FirebaseFirestore.instance.collection('users').doc(userId).update({
      'profilePicUrl': url,
      'updatedAt': now,
    });
    // Trigger reactivity so the You page updates its image
    updateCounter.value++;
  }

  Future<Map<String, dynamic>> getUserDetails(String userId) async {
    final doc =
        await FirebaseFirestore.instance.collection('users').doc(userId).get();
    return doc.data() ?? {};
  }

  Future<void> updateUserDetails(
    String userId,
    String key,
    dynamic value,
  ) async {
    final now = DateTime.now().toIso8601String();
    await FirebaseFirestore.instance.collection('users').doc(userId).update({
      key: value,
      'updatedAt': now,
    });
    updateCounter.value++;
  }

  int _parseInt(dynamic val) {
    if (val == null) return 0;
    if (val is int) return val;
    return int.tryParse(val.toString()) ?? 0;
  }

  Future<Map<String, int>> getGoals(String userId) async {
    final snap =
        await FirebaseFirestore.instance
            .collection('dailyGoals')
            .doc(userId)
            .get();
    if (snap.exists && snap.data() != null) {
      return snap.data()!.map((key, value) => MapEntry(key, _parseInt(value)));
    }
    return {};
  }

  Future<Map<String, Map<String, int>>> getLogs(String userId) async {
    final snapshot =
        await FirebaseFirestore.instance
            .collection('dailyLogs')
            .doc(userId)
            .collection('entries')
            .get();
    final Map<String, Map<String, int>> result = {};
    for (final doc in snapshot.docs) {
      final m = doc.data();
      result[doc.id] = m.map((key, value) => MapEntry(key, _parseInt(value)));
    }
    return result;
  }

  Future<void> logStep(String userId, String date, int steps) async {
    await FirebaseFirestore.instance
        .collection('dailyLogs')
        .doc(userId)
        .collection('entries')
        .doc(date)
        .set({'steps': steps}, SetOptions(merge: true));
  }

  Future<void> updateLogs(
    String userId,
    String date,
    Map<String, int> metrics,
  ) async {
    await FirebaseFirestore.instance
        .collection('dailyLogs')
        .doc(userId)
        .collection('entries')
        .doc(date)
        .set(metrics, SetOptions(merge: true));
    updateCounter.value++;
  }

  Future<void> saveLiveSession(LiveSessionData session) async {
    final String uId = session.userId;
    final String dateKey = session.date;

    await FirebaseFirestore.instance
        .collection('liveSessions')
        .doc(uId)
        .collection('sessions')
        .doc(session.id)
        .set(session.toMap());

    final logDoc =
        await FirebaseFirestore.instance
            .collection('dailyLogs')
            .doc(uId)
            .collection('entries')
            .doc(dateKey)
            .get();
    Map<String, int> currentLog = {};
    if (logDoc.exists) {
      currentLog = (logDoc.data() ?? {}).map(
        (k, v) => MapEntry(k, _parseInt(v)),
      );
    }

    final int addedMinutes = (session.durationSeconds / 60).round();

    final newLog = {
      'steps': (currentLog['steps'] ?? 0) + session.steps,
      'distanceMeters':
          (currentLog['distanceMeters'] ?? 0) + session.distanceMeters.toInt(),
      'calories': (currentLog['calories'] ?? 0) + session.calories,
      'moveMinutes': (currentLog['moveMinutes'] ?? 0) + addedMinutes,
      'workoutMinutes': (currentLog['workoutMinutes'] ?? 0) + addedMinutes,
      'workoutSessions': (currentLog['workoutSessions'] ?? 0) + 1,
      'fitiPoints': (currentLog['fitiPoints'] ?? 0) + session.fitiPoints,
    };

    await FirebaseFirestore.instance
        .collection('dailyLogs')
        .doc(uId)
        .collection('entries')
        .doc(dateKey)
        .set(newLog, SetOptions(merge: true));

    // Record to hourly bucket for hour-by-hour day chart
    final int sessionHour = DateTime.parse(session.startTime).hour;
    await _updateHourlyMetrics(uId, dateKey, sessionHour, {
      'steps': session.steps,
      'distanceMeters': session.distanceMeters.toInt(),
      'calories': session.calories,
      'fitiPoints': session.fitiPoints,
      'moveMinutes': addedMinutes,
    });

    updateCounter.value++;
  }

  Future<void> saveLoggedSession(LoggedSessionData session) async {
    final String uId = session.userId;
    final String dateKey = session.date;

    await FirebaseFirestore.instance
        .collection('loggedSessions')
        .doc(uId)
        .collection('sessions')
        .doc(session.id)
        .set(session.toMap());

    final logDoc =
        await FirebaseFirestore.instance
            .collection('dailyLogs')
            .doc(uId)
            .collection('entries')
            .doc(dateKey)
            .get();
    Map<String, int> currentLog = {};
    if (logDoc.exists) {
      currentLog = (logDoc.data() ?? {}).map(
        (k, v) => MapEntry(k, _parseInt(v)),
      );
    }

    final int addedMinutes = (session.durationSeconds / 60).round();

    final newLog = {
      'steps': (currentLog['steps'] ?? 0) + session.steps,
      'distanceMeters':
          (currentLog['distanceMeters'] ?? 0) + session.distanceMeters.toInt(),
      'calories': (currentLog['calories'] ?? 0) + session.calories,
      'moveMinutes': (currentLog['moveMinutes'] ?? 0) + addedMinutes,
      'workoutMinutes': (currentLog['workoutMinutes'] ?? 0) + addedMinutes,
      'workoutSessions': (currentLog['workoutSessions'] ?? 0) + 1,
    };

    await FirebaseFirestore.instance
        .collection('dailyLogs')
        .doc(uId)
        .collection('entries')
        .doc(dateKey)
        .set(newLog, SetOptions(merge: true));
    updateCounter.value++;
  }

  // ── Hourly logs ───────────────────────────────────────────────────────────

  /// Internal: increment metric values in an hourly bucket.
  /// Key format: 'yyyy-MM-dd_HH' (e.g. '2024-01-15_14').
  Future<void> _updateHourlyMetrics(
    String userId,
    String date,
    int hour,
    Map<String, int> delta,
  ) async {
    final key = '${date}_${hour.toString().padLeft(2, '0')}';
    final docRef = FirebaseFirestore.instance
        .collection('hourlyLogs')
        .doc(userId)
        .collection('entries')
        .doc(key);
    final snap = await docRef.get();
    final current =
        snap.exists
            ? (snap.data() ?? {}).map((k, v) => MapEntry(k, _parseInt(v)))
            : <String, int>{};
    final updated = Map<String, int>.from(current);
    delta.forEach((k, v) => updated[k] = (updated[k] ?? 0) + v);
    await docRef.set(updated);
  }

  /// Public: write arbitrary hourly metrics (e.g. from step counter).
  Future<void> updateHourlyLogs(
    String userId,
    String date,
    int hour,
    Map<String, int> metrics,
  ) async {
    await _updateHourlyMetrics(userId, date, hour, metrics);
  }

  /// Fetch all hourly log buckets for a user.
  // ignore: unintended_html_in_doc_comment
  /// Returns Map<date ('yyyy-MM-dd'), Map<hour (0–23), Map<metric, value>>>.
  Future<Map<String, Map<int, Map<String, int>>>> getAllHourlyLogs(
    String userId,
  ) async {
    final snapshot =
        await FirebaseFirestore.instance
            .collection('hourlyLogs')
            .doc(userId)
            .collection('entries')
            .get();
    final Map<String, Map<int, Map<String, int>>> result = {};
    for (final doc in snapshot.docs) {
      // doc.id: 'yyyy-MM-dd_HH'
      final underscoreIdx = doc.id.lastIndexOf('_');
      if (underscoreIdx < 0) continue;
      final date = doc.id.substring(0, underscoreIdx);
      final hour = int.tryParse(doc.id.substring(underscoreIdx + 1)) ?? -1;
      if (hour < 0) continue;
      result.putIfAbsent(date, () => {})[hour] = doc.data().map(
        (k, v) => MapEntry(k, _parseInt(v)),
      );
    }
    return result;
  }

  Future<Map<String, LiveSessionData>> getLiveSessions(String userId) async {
    final snapshot =
        await FirebaseFirestore.instance
            .collection('liveSessions')
            .doc(userId)
            .collection('sessions')
            .get();
    return Map.fromEntries(
      snapshot.docs.map((doc) {
        final data = doc.data();
        return MapEntry(
          doc.id,
          LiveSessionData(
            id: data['id']?.toString() ?? doc.id,
            userId: data['userId']?.toString() ?? '',
            date: data['date']?.toString() ?? '',
            activityType: data['activityType']?.toString() ?? '',
            durationSeconds: _parseInt(data['durationSeconds']),
            distanceMeters: (data['distanceMeters'] as num?)?.toDouble() ?? 0.0,
            steps: _parseInt(data['steps']),
            calories: _parseInt(data['calories']),
            fitiPoints: _parseInt(data['fitiPoints']),
            startTime: data['startTime']?.toString() ?? '',
            endTime: data['endTime']?.toString() ?? '',
            routePoints: data['routePoints'],
          ),
        );
      }),
    );
  }
}
