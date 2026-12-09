import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:ren_app/firebase_options.dart';

/// Top-level handler for FCM messages received when the app is in background or terminated.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler (RemoteMessage message) async {
  await Firebase.initializeApp (options: DefaultFirebaseOptions.currentPlatform);
  debugPrint ('FCM Background Message: ${message.messageId} - ${message.notification?.title}');
}

class NotificationService {
  NotificationService._ ();
  static final NotificationService instance = NotificationService._ ();

  static const String channelId = 'kuenta_high_importance_channel';
  static const String channelName = 'Kuenta Alerts & Broadcasts';
  static const String channelDesc =
      'Automated low-stock alerts and critical store broadcast updates.';
  static const String broadcastTopic = 'all_users';

  final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin ();

  bool _initialized = false;
  String? _latestFcmToken;

  Future<void> init () async {
    if (_initialized) return;
    _initialized = true;

    try {
      // 1. Initialize Local Notifications
      const androidInit = AndroidInitializationSettings ('@mipmap/ic_launcher');
      const darwinInit = DarwinInitializationSettings (
        requestAlertPermission: true,
        requestBadgePermission: true,
        requestSoundPermission: true,
      );
      const initSettings = InitializationSettings (
        android: androidInit,
        iOS: darwinInit,
      );

      await _localNotifications.initialize (settings: initSettings);

      // 2. Create High Importance Android Notification Channel
      const androidChannel = AndroidNotificationChannel (
        channelId,
        channelName,
        description: channelDesc,
        importance: Importance.max,
        playSound: true,
        enableVibration: true,
      );

      final androidPlugin = _localNotifications
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          > ();
      await androidPlugin?.createNotificationChannel (androidChannel);
      await androidPlugin?.requestNotificationsPermission ();

      // 3. Request Firebase Messaging Permissions
      final settings = await _messaging.requestPermission (
        alert: true,
        badge: true,
        sound: true,
      );
      debugPrint ('FCM Permission status: ${settings.authorizationStatus}');

      // Show foreground notifications on iOS
      await _messaging.setForegroundNotificationPresentationOptions (
        alert: true,
        badge: true,
        sound: true,
      );

      // 4. Subscribe to broadcast topic (Android / iOS)
      if (!kIsWeb &&
          (defaultTargetPlatform == TargetPlatform.android ||
              defaultTargetPlatform == TargetPlatform.iOS)) {
        await _messaging.subscribeToTopic (broadcastTopic);
        debugPrint ('Subscribed to FCM broadcast topic: $broadcastTopic');
      }

      // 5. Listen for FCM registration & register device token
      _messaging.onRegistered.listen ((newToken) {
        _latestFcmToken = newToken;
        saveFcmToken (tokenOverride: newToken);
      });
      await _messaging.register ();

      // 6. Handle foreground push messages (FCM Broadcasts & Direct Pushes)
      FirebaseMessaging.onMessage.listen ((RemoteMessage message) async {
        final title =
            message.notification?.title ??
            message.data['title']?.toString () ??
            'Kuenta Update';
        final body =
            message.notification?.body ??
            message.data['body']?.toString () ??
            'You have a new notification.';
        final type = message.data['type']?.toString () ?? 'broadcast';

        await showLocalNotification (title: title, body: body);
        await _saveNotificationToFirestore (
          title: title,
          body: body,
          type: type,
        );
      });

      // 7. Handle tap when app is opened from background via notification
      FirebaseMessaging.onMessageOpenedApp.listen ((RemoteMessage message) {
        debugPrint (
          'Notification tapped (background): ${message.notification?.title}',
        );
      });
    } catch (e) {
      debugPrint ('NotificationService init error: $e');
    }
  }

  /// Saves the current device's FCM token to the logged-in user's Firestore doc.
  Future<void> saveFcmToken ({String? tokenOverride}) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;

      final token = tokenOverride ?? _latestFcmToken;
      if (token == null || token.isEmpty) {
        await _messaging.register ();
        return;
      }

      await FirebaseFirestore.instance
          .collection ('users')
          .doc (user.uid)
          .set ({
            'fcmToken': token,
            'fcmUpdatedAt': FieldValue.serverTimestamp (),
          }, SetOptions (merge: true));

      debugPrint ('FCM Token saved for ${user.uid}: $token');
    } catch (e) {
      debugPrint ('Error saving FCM token: $e');
    }
  }

  /// Displays a system push notification banner on the device.
  Future<void> showLocalNotification ({
    required String title,
    required String body,
    String? payload,
  }) async {
    try {
      final androidDetails = AndroidNotificationDetails (
        channelId,
        channelName,
        channelDescription: channelDesc,
        importance: Importance.max,
        priority: Priority.high,
        color: const Color (0xFFE5412A),
        playSound: true,
        enableVibration: true,
        icon: '@mipmap/ic_launcher',
      );
      const darwinDetails = DarwinNotificationDetails (
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      );
      final details = NotificationDetails (
        android: androidDetails,
        iOS: darwinDetails,
      );

      final notificationId =
          DateTime.now ().millisecondsSinceEpoch.remainder (100000);

      await _localNotifications.show (
        id: notificationId,
        title: title,
        body: body,
        notificationDetails: details,
        payload: payload,
      );
    } catch (e) {
      debugPrint ('Error showing local notification: $e');
    }
  }

  /// Automated alert triggered when a product reaches Low Stock (<= 5) or Out of Stock (0).
  Future<void> triggerStockAlert ({
    required String productName,
    required int stock,
    required String unit,
  }) async {
    if (stock > 5) return;

    final bool isOut = stock == 0;
    final String title = isOut ? 'Out of Stock Alert' : 'Low Stock Alert';
    final String body = isOut
        ? '"$productName" is now out of stock! Restock soon.'
        : '"$productName" is running low ($stock $unit left).';
    final String type = isOut ? 'out_of_stock' : 'low_stock';

    await showLocalNotification (title: title, body: body);
    await _saveNotificationToFirestore (
      title: title,
      body: body,
      type: type,
      productName: productName,
    );
  }

  /// Sends a test push notification so the user can verify alerts immediately.
  Future<void> sendTestNotification () async {
    const title = 'Kuenta Notifications Active';
    const body =
        'Push notifications are working! You will receive low-stock alerts and broadcast updates here.';
    await showLocalNotification (title: title, body: body);
    await _saveNotificationToFirestore (
      title: title,
      body: body,
      type: 'broadcast',
    );
  }

  /// Saves a notification record to Firestore under users/{uid}/notifications.
  Future<void> _saveNotificationToFirestore ({
    required String title,
    required String body,
    required String type,
    String? productName,
  }) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;

      await FirebaseFirestore.instance
          .collection ('users')
          .doc (user.uid)
          .collection ('notifications')
          .add ({
            'title': title,
            'body': body,
            'type': type,
            'productName': ?productName,
            'isRead': false,
            'createdAt': FieldValue.serverTimestamp (),
          });
    } catch (e) {
      debugPrint ('Error saving notification to Firestore: $e');
    }
  }
}
