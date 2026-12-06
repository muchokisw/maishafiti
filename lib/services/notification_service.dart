import 'package:flutter/material.dart';
import 'package:another_flushbar/flushbar.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:maishafiti/home/activity/track.dart';

class NotificationService {
  NotificationService._();

  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();

  static const int _trackingNotificationId = 1001;
  static const String _trackingPayload = 'track_live';

  static Future<void> initialize() async {
    const android = AndroidInitializationSettings('@drawable/ic_notification');
    const ios = DarwinInitializationSettings();
    const settings = InitializationSettings(android: android, iOS: ios);

    await _plugin.initialize(
      settings,
      onDidReceiveNotificationResponse: _onNotificationResponse,
      onDidReceiveBackgroundNotificationResponse: _onBackgroundNotificationTap,
    );
  }

  @pragma('vm:entry-point')
  static void _onBackgroundNotificationTap(NotificationResponse response) {
    // App relaunch path. Foreground tap navigation is handled below.
  }

  static void _onNotificationResponse(NotificationResponse response) {
    if (response.payload == _trackingPayload) {
      final nav = navigatorKey.currentState;
      if (nav == null) return;

      // Pop back to the existing TrackPage if it's already in the stack,
      // otherwise push a new one. This prevents showing the selection screen
      // when the user taps the notification while tracking is in progress.
      bool found = false;
      nav.popUntil((route) {
        if (route.settings.name == '/track') found = true;
        return found || route.isFirst;
      });

      if (!found) {
        nav.push(
          MaterialPageRoute(
            settings: const RouteSettings(name: '/track'),
            builder: (_) => const TrackPage(),
          ),
        );
      }
    }
  }

  static Future<void> showTrackingNotification(String activityType) async {
    const androidDetails = AndroidNotificationDetails(
      'live_tracking',
      'Live activity tracking',
      channelDescription: 'Shows while a workout is actively being tracked',
      importance: Importance.max,
      priority: Priority.max,
      ongoing: true,
      autoCancel: false,
      onlyAlertOnce: true,
      category: AndroidNotificationCategory.workout,
      visibility: NotificationVisibility.public,
    );
    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentSound: false,
      presentBadge: false,
    );
    const details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    await _plugin.show(
      _trackingNotificationId,
      'Currently tracking $activityType',
      'Tap to see workout',
      details,
      payload: _trackingPayload,
    );
  }

  static Future<void> cancelTrackingNotification() async {
    await _plugin.cancel(_trackingNotificationId);
  }

  static int _socialNotifId = 2000;
  static int _nextSocialId() => _socialNotifId++;

  /// Shows a lock-screen / notification-drawer banner for a social event.
  static Future<void> showSocialNotification({
    required String title,
    required String body,
  }) async {
    final androidDetails = AndroidNotificationDetails(
      'social',
      'Social',
      channelDescription:
          'Friend requests, likes, comments and other social activity',
      importance: Importance.high,
      priority: Priority.high,
      autoCancel: true,
      visibility: NotificationVisibility.public,
      styleInformation: BigTextStyleInformation(body),
    );
    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );
    await _plugin.show(
      _nextSocialId(),
      title,
      body.isNotEmpty ? body : null,
      NotificationDetails(android: androidDetails, iOS: iosDetails),
    );
  }

  static Future<void> showTopFlushbar(
    String message, {
    Duration duration = const Duration(seconds: 3),
  }) async {
    final context = navigatorKey.currentContext;
    if (context == null) return;

    final isLight = Theme.of(context).brightness == Brightness.light;
    await Flushbar<void>(
      messageText: Text(
        message,
        textAlign: TextAlign.center,
        style: TextStyle(
          color: isLight ? Colors.white : Colors.black,
          fontWeight: FontWeight.bold,
        ),
      ),
      flushbarPosition: FlushbarPosition.TOP,
      duration: duration,
      backgroundColor: isLight ? Colors.teal[900]! : Colors.teal[100]!,
      margin: const EdgeInsets.all(16),
      borderRadius: BorderRadius.circular(12),
    ).show(context);
  }
}
