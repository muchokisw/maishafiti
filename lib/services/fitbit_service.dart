import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;

import 'local_db.dart';

/// Integrates with the Google Fit REST API.
///
/// Fitbit devices sync data to the Fitbit app → Google Fit (cloud), so this
/// service captures both native Google Fit data and any Fitbit data that has
/// been synced to Google Fit.
///
/// Setup (one-time):
/// 1. Open Google Cloud Console → your Firebase project.
/// 2. Enable the "Google Fitness API".
/// 3. No extra OAuth client ID needed — the existing google-services.json
///    already contains the Android OAuth client used by google_sign_in.
class GoogleFitService {
  static final GoogleFitService instance = GoogleFitService._internal();
  factory GoogleFitService() => instance;
  GoogleFitService._internal();

  static const _kConnected = 'gfit_connected';

  static const List<String> _fitnessScopes = [
    'https://www.googleapis.com/auth/fitness.activity.read',
  ];

  final _storage = const FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  // Shared GoogleSignIn instance for fitness scope management.
  final _googleSignIn = GoogleSignIn(scopes: _fitnessScopes);

  // ── Public API ────────────────────────────────────────────────────────────

  Future<bool> isConnected() async {
    return await _storage.read(key: _kConnected) == 'true';
  }

  /// Requests the fitness scope from the currently signed-in Google account.
  /// Shows a Google consent dialog if not yet granted.
  /// Returns [true] on success, [false] if the user cancelled.
  Future<bool> connect() async {
    // Reuse existing sign-in session, or prompt interactively.
    // The fitness scopes declared in the constructor are included in the
    // consent screen automatically.
    var account = await _googleSignIn.signInSilently();
    account ??= await _googleSignIn.signIn();
    if (account == null) return false;

    await _storage.write(key: _kConnected, value: 'true');
    await _writeRtdbRecord();
    return true;
  }

  /// Removes the Google Fit connection and clears the Firestore record.
  Future<void> disconnect() async {
    await _storage.delete(key: _kConnected);
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid != null) {
      await FirebaseFirestore.instance
          .collection('devices')
          .doc(uid)
          .collection('items')
          .doc('googlefit')
          .delete();
    }
  }

  /// Fetches the last 7 days of activity data from Google Fit and merges it
  /// into dailyLogs via [LocalDB].
  Future<void> syncData() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    final token = await _getAccessToken();
    if (token == null) throw Exception('Not signed in to Google Fit.');

    final now = DateTime.now();
    final start = now.subtract(const Duration(days: 7));

    final resp = await http.post(
      Uri.parse(
        'https://www.googleapis.com/fitness/v1/users/me/dataset:aggregate',
      ),
      headers: {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'aggregateBy': [
          {'dataTypeName': 'com.google.step_count.delta'},
          {'dataTypeName': 'com.google.calories.expended'},
          {'dataTypeName': 'com.google.distance.delta'},
          {'dataTypeName': 'com.google.active_minutes'},
        ],
        'bucketByTime': {'durationMillis': 86400000},
        'startTimeMillis': start.millisecondsSinceEpoch,
        'endTimeMillis': now.millisecondsSinceEpoch,
      }),
    );

    if (resp.statusCode == 401) {
      await _storage.delete(key: _kConnected);
      throw Exception('Google Fit access was revoked. Please reconnect.');
    }
    if (resp.statusCode != 200) {
      throw Exception('Google Fit API error (${resp.statusCode}).');
    }

    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    final buckets = data['bucket'] as List? ?? [];
    final Map<String, Map<String, int>> dailyMetrics = {};

    for (final bucket in buckets) {
      final startMs = int.tryParse(bucket['startTimeMillis'].toString()) ?? 0;
      final dt = DateTime.fromMillisecondsSinceEpoch(startMs);
      final dateKey =
          '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';

      final datasets = bucket['dataset'] as List? ?? [];
      for (final dataset in datasets) {
        final points = dataset['point'] as List? ?? [];
        for (final point in points) {
          final typeName = point['dataTypeName'] as String? ?? '';
          final values = point['value'] as List? ?? [];
          if (values.isEmpty) continue;

          final first = values[0] as Map<String, dynamic>;
          final intVal = (first['intVal'] as int?) ?? 0;
          final fpVal = (first['fpVal'] as num?)?.toInt() ?? 0;

          if (typeName.contains('step_count')) {
            if (intVal > 0) _add(dailyMetrics, dateKey, 'steps', intVal);
          } else if (typeName.contains('calories')) {
            if (fpVal > 0) _add(dailyMetrics, dateKey, 'calories', fpVal);
          } else if (typeName.contains('distance')) {
            if (fpVal > 0) _add(dailyMetrics, dateKey, 'distanceMeters', fpVal);
          } else if (typeName.contains('active_minutes')) {
            if (intVal > 0) _add(dailyMetrics, dateKey, 'moveMinutes', intVal);
          }
        }
      }
    }

    // Derive fitiPoints from steps (same formula as HealthSyncService)
    for (final entry in dailyMetrics.entries) {
      final steps = entry.value['steps'] ?? 0;
      if (steps > 0) {
        _add(dailyMetrics, entry.key, 'fitiPoints', (steps * 30) ~/ 10000);
      }
    }

    for (final entry in dailyMetrics.entries) {
      await LocalDB.instance.updateLogs(uid, entry.key, entry.value);
    }

    await FirebaseFirestore.instance
        .collection('devices')
        .doc(uid)
        .collection('items')
        .doc('googlefit')
        .update({
          'lastSync': DateTime.now().millisecondsSinceEpoch,
          'connected': true,
        });
  }

  // ── Helpers ───────────────────────────────────────────────────────────────

  Future<String?> _getAccessToken() async {
    final account = await _googleSignIn.signInSilently();
    if (account == null) return null;
    final auth = await account.authentication;
    return auth.accessToken;
  }

  Future<void> _writeRtdbRecord() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    await FirebaseFirestore.instance
        .collection('devices')
        .doc(uid)
        .collection('items')
        .doc('googlefit')
        .set({
          'type': 'googlefit',
          'displayName': 'Google Fit & Fitbit',
          'connected': true,
          'lastSync': 0,
          'syncedMetrics': [
            'steps',
            'calories',
            'distanceMeters',
            'moveMinutes',
          ],
        });
  }

  void _add(
    Map<String, Map<String, int>> m,
    String date,
    String key,
    int value,
  ) {
    (m.putIfAbsent(date, () => {}))[key] = ((m[date]?[key]) ?? 0) + value;
  }
}
