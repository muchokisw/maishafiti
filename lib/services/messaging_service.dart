import 'dart:async';
import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'notification_service.dart';

/// Handles sending messages, writing notifications to RTDB, and
/// showing local system banners (lock-screen + notification drawer).
class MessagingService {
  MessagingService._();

  static final _plugin = FlutterLocalNotificationsPlugin();

  static const _socialChannelId = 'social';
  static const _socialChannelName = 'Social';

  static int _notifId = 2000;
  static int _nextId() => _notifId++;

  // ── Initialise ────────────────────────────────────────────────────────────

  static Future<void> initialize() async {
    if (kIsWeb) return;
    const android = AndroidInitializationSettings('@mipmap/launcher_icon');
    const ios = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );
    await _plugin.initialize(
      const InitializationSettings(android: android, iOS: ios),
    );
  }

  // ── Send a message ────────────────────────────────────────────────────────

  static Future<void> sendMessage({
    required String conversationId,
    required String senderUid,
    required String receiverUid,
    required String text,
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await FirebaseFirestore.instance
        .collection('messages')
        .doc(conversationId)
        .collection('entries')
        .add({
          'senderUserId': senderUid,
          'text': text,
          'createdAt': now,
          'read': false,
        });

    // Update both parties' conversation records
    final convData = {'lastMessage': text, 'lastMessageAt': now};
    await Future.wait([
      FirebaseFirestore.instance
          .collection('conversations')
          .doc(senderUid)
          .collection('chats')
          .doc(conversationId)
          .set({
            ...convData,
            'otherUserId': receiverUid,
            'unreadCount': 0,
          }, SetOptions(merge: true)),
      FirebaseFirestore.instance
          .collection('conversations')
          .doc(receiverUid)
          .collection('chats')
          .doc(conversationId)
          .set({
            ...convData,
            'otherUserId': senderUid,
            'unreadCount': FieldValue.increment(1),
          }, SetOptions(merge: true)),
    ]);

    // Fetch sender display name for the notification
    final userSnap =
        await FirebaseFirestore.instance
            .collection('users')
            .doc(senderUid)
            .get();
    final socialSnap =
        await FirebaseFirestore.instance
            .collection('socialUsers')
            .doc(senderUid)
            .get();
    String senderName = 'Someone';
    String senderAvatar = '';
    if (userSnap.exists) {
      final d = userSnap.data()!;
      senderName = d['displayName']?.toString() ?? senderName;
      senderAvatar = d['photoUrl']?.toString() ?? '';
    }
    if (socialSnap.exists) {
      final d = socialSnap.data()!;
      final s = d['displayName']?.toString() ?? '';
      if (s.isNotEmpty) senderName = s;
      if (senderAvatar.isEmpty) {
        senderAvatar = d['avatarUrl']?.toString() ?? '';
      }
    }

    // Write notification to receiver's RTDB node
    await notifyMessage(
      receiverUid: receiverUid,
      senderUid: senderUid,
      senderName: senderName,
      senderAvatar: senderAvatar,
      conversationId: conversationId,
      text: text,
    );
  }

  // ── Notification writers ──────────────────────────────────────────────────

  static Future<void> notifyMessage({
    required String receiverUid,
    required String senderUid,
    required String senderName,
    required String senderAvatar,
    required String conversationId,
    required String text,
  }) async {
    // Write to receiver's RTDB notifications node for badge/unread count.
    // Do NOT fire a local notification here — that would show on the sender's
    // device (since sendMessage is called from the sender). The receiver sees
    // the unread count update via their real-time stream.
    await _writeNotification(
      uid: receiverUid,
      type: 'message',
      title: senderName,
      body: text,
      fromUserId: senderUid,
      payload: {
        'conversationId': conversationId,
        'senderName': senderName,
        'senderAvatar': senderAvatar,
      },
    );
  }

  static Future<void> notifyLike({
    required String receiverUid,
    required String likerUid,
    required String likerName,
    required String postId,
    required String authorId,
  }) async {
    await _writeNotification(
      uid: receiverUid,
      type: 'like',
      title: '$likerName liked your post',
      body: '',
      fromUserId: likerUid,
      payload: {'postId': postId, 'authorId': authorId},
    );
    await _showLocalNotification(
      id: _nextId(),
      channelId: _socialChannelId,
      channelName: _socialChannelName,
      title: 'New like',
      body: '$likerName liked your post',
    );
  }

  static Future<void> notifyComment({
    required String receiverUid,
    required String commenterUid,
    required String commenterName,
    required String postId,
    required String authorId,
    required String commentText,
  }) async {
    await _writeNotification(
      uid: receiverUid,
      type: 'comment',
      title: '$commenterName commented on your post',
      body: commentText,
      fromUserId: commenterUid,
      payload: {'postId': postId, 'authorId': authorId},
    );
    await _showLocalNotification(
      id: _nextId(),
      channelId: _socialChannelId,
      channelName: _socialChannelName,
      title: '$commenterName commented',
      body: commentText,
    );
  }

  static Future<void> notifyFriendRequest({
    required String receiverUid,
    required String senderUid,
    required String senderName,
  }) async {
    await _writeNotification(
      uid: receiverUid,
      type: 'friend_request',
      title: '$senderName sent you a friend request',
      body: '',
      fromUserId: senderUid,
      payload: {},
    );
    await _showLocalNotification(
      id: _nextId(),
      channelId: _socialChannelId,
      channelName: _socialChannelName,
      title: 'Friend request',
      body: '$senderName sent you a friend request',
    );
  }

  static Future<void> notifyFriendAccepted({
    required String receiverUid,
    required String acceptorUid,
    required String acceptorName,
  }) async {
    await _writeNotification(
      uid: receiverUid,
      type: 'friend_accept',
      title: '$acceptorName accepted your friend request',
      body: '',
      fromUserId: acceptorUid,
      payload: {},
    );
    await _showLocalNotification(
      id: _nextId(),
      channelId: _socialChannelId,
      channelName: _socialChannelName,
      title: 'Friend request accepted',
      body: '$acceptorName is now your friend',
    );
  }

  static Future<void> notifyChallengeInvite({
    required String receiverUid,
    required String inviterUid,
    required String inviterName,
    required String challengeId,
    required String challengeTitle,
  }) async {
    await _writeNotification(
      uid: receiverUid,
      type: 'challenge',
      title: '$inviterName invited you to a challenge',
      body: challengeTitle,
      fromUserId: inviterUid,
      payload: {'challengeId': challengeId},
    );
    await _showLocalNotification(
      id: _nextId(),
      channelId: _socialChannelId,
      channelName: _socialChannelName,
      title: 'Challenge invite',
      body: '$inviterName: $challengeTitle',
    );
  }

  // ── Helpers ───────────────────────────────────────────────────────────────

  static Future<void> _writeNotification({
    required String uid,
    required String type,
    required String title,
    required String body,
    required String fromUserId,
    required Map<String, dynamic> payload,
  }) async {
    await FirebaseFirestore.instance
        .collection('notifications')
        .doc(uid)
        .collection('items')
        .add({
          'type': type,
          'title': title,
          'body': body,
          'fromUserId': fromUserId,
          'read': false,
          'createdAt': DateTime.now().millisecondsSinceEpoch,
          'payload': payload,
        });
  }

  static Future<void> _showLocalNotification({
    required int id,
    required String channelId,
    required String channelName,
    required String title,
    required String body,
  }) async {
    if (kIsWeb) return;
    final androidDetails = AndroidNotificationDetails(
      channelId,
      channelName,
      importance: Importance.high,
      priority: Priority.high,
      autoCancel: true,
      visibility: NotificationVisibility.public,
      styleInformation: BigTextStyleInformation(body),
    );
    final iosDetails = const DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );
    await _plugin.show(
      id,
      title,
      body,
      NotificationDetails(android: androidDetails, iOS: iosDetails),
    );

    // Update app badge count (iOS + Android via plugin)
    if (!kIsWeb && (Platform.isIOS || Platform.isAndroid)) {
      await _updateAppBadge();
    }
  }

  // ── Social notification listener ──────────────────────────────────────────

  static StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _notifSub;
  static int _listenStartedAt = 0;

  /// Call after login. Watches the user's notification collection and fires
  /// a local system notification for every new item that arrives.
  static void startListening(String uid) {
    _notifSub?.cancel();
    _listenStartedAt = DateTime.now().millisecondsSinceEpoch;
    _notifSub = FirebaseFirestore.instance
        .collection('notifications')
        .doc(uid)
        .collection('items')
        .where('createdAt', isGreaterThan: _listenStartedAt)
        .orderBy('createdAt')
        .snapshots()
        .listen((snap) {
      for (final change in snap.docChanges) {
        if (change.type == DocumentChangeType.added) {
          final data = change.doc.data()!;
          final title = data['title']?.toString() ?? '';
          final body = data['body']?.toString() ?? '';
          if (title.isNotEmpty) {
            NotificationService.showSocialNotification(
              title: title,
              body: body,
            );
          }
        }
      }
    });
  }

  static void stopListening() {
    _notifSub?.cancel();
    _notifSub = null;
  }

  static Future<void> _updateAppBadge() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    final notifSnap =
        await FirebaseFirestore.instance
            .collection('notifications')
            .doc(uid)
            .collection('items')
            .where('read', isEqualTo: false)
            .get();
    int count = notifSnap.docs.length;
    final convSnap =
        await FirebaseFirestore.instance
            .collection('conversations')
            .doc(uid)
            .collection('chats')
            .get();
    count += convSnap.docs.fold<int>(
      0,
      (s, d) => s + ((d.data()['unreadCount'] as int?) ?? 0),
    );
    await _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >()
        ?.requestPermissions(badge: true);
    await _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >()
        ?.getActiveNotifications();
    // Set badge via show with 0 body to update count — use DarwinNotificationDetails badge
    if (Platform.isIOS) {
      await _plugin.show(
        9999,
        null,
        null,
        NotificationDetails(iOS: DarwinNotificationDetails(badgeNumber: count)),
      );
    }
  }
}
