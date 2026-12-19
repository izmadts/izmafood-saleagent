import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../navigation.dart';
import '../providers/notification_provider.dart';
import 'api_service.dart';

/// Must be a top-level (or static) function - the Dart VM runs this in its
/// own isolate when a push arrives while the app is backgrounded/terminated,
/// so it can't close over any app state. Android already shows the
/// notification itself in this case (using the `notification` payload +
/// the default channel declared in AndroidManifest.xml); this handler only
/// exists so Firebase has somewhere to route the wake-up, and as a place to
/// do any(future) local logging/analytics - it deliberately does nothing to
/// the UI right now.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
}

/// Push notifications for admin actions on this agent's sales/payments
/// (confirm/reject) and general admin communication (policy/commission
/// updates). Initialize once at startup via [initialize]; register the FCM
/// token with the backend once the agent is actually logged in (see
/// AuthProvider) - an anonymous/pre-login token is useless to the server.
class FcmService {
  FcmService._internal();
  static final FcmService instance = FcmService._internal();

  static const _channelId = 'admin_updates';
  static const _channelName = 'Admin Updates';
  static const _channelDescription = 'Approvals, rejections, and other updates from admin';

  final FlutterLocalNotificationsPlugin _localNotifications = FlutterLocalNotificationsPlugin();
  final ApiService _apiService = ApiService();
  bool _initialized = false;

  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;

    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

    await _localNotifications.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/launcher_icon'),
        iOS: DarwinInitializationSettings(),
      ),
      onDidReceiveNotificationResponse: (response) {
        final payload = response.payload;
        if (payload != null) _handleTap(jsonDecode(payload) as Map<String, dynamic>);
      },
    );

    await _localNotifications
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(const AndroidNotificationChannel(
          _channelId,
          _channelName,
          description: _channelDescription,
          importance: Importance.high,
          playSound: true,
        ));

    await FirebaseMessaging.instance.requestPermission(alert: true, badge: true, sound: true);

    // iOS: show the system alert/sound even while the app is in the
    // foreground (Android is handled manually below via onMessage, since
    // Android never auto-displays a foreground notification at all).
    await FirebaseMessaging.instance.setForegroundNotificationPresentationOptions(
      alert: true,
      badge: true,
      sound: true,
    );

    FirebaseMessaging.onMessage.listen(_showForegroundNotification);
    FirebaseMessaging.onMessageOpenedApp.listen((message) => _handleTap(message.data));

    // The app may have been launched BY tapping a notification while fully
    // terminated - onMessageOpenedApp only fires for background (not
    // terminated) taps, so this covers the cold-start case.
    final initialMessage = await FirebaseMessaging.instance.getInitialMessage();
    if (initialMessage != null) _handleTap(initialMessage.data);
  }

  Future<void> _showForegroundNotification(RemoteMessage message) async {
    final notification = message.notification;
    if (notification == null) return;

    await _localNotifications.show(
      message.hashCode,
      notification.title,
      notification.body,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          _channelName,
          channelDescription: _channelDescription,
          importance: Importance.high,
          priority: Priority.high,
          playSound: true,
        ),
        iOS: DarwinNotificationDetails(presentSound: true),
      ),
      payload: jsonEncode(message.data),
    );

    NotificationProvider.instance?.bumpUnread();
  }

  /// Routes a tapped notification to the relevant screen. `type`/`sale_id`
  /// are set server-side (see WSERP's FcmService) to match whatever
  /// triggered the push - anything unrecognized just falls through to the
  /// dashboard instead of failing silently.
  void _handleTap(Map<String, dynamic> data) {
    final saleId = int.tryParse(data['sale_id']?.toString() ?? '');
    final nav = navigatorKey.currentState;
    if (nav == null) return;

    final type = data['type']?.toString() ?? '';
    if (type.startsWith('task_')) {
      // "Aaj ka Kaam" reminders: promises open on the promises tab.
      nav.pushNamed('/tasks', arguments: type == 'task_promise' ? 2 : 0);
    } else if (saleId != null) {
      nav.pushNamed('/sale-detail', arguments: saleId);
    } else {
      nav.pushNamed('/home');
    }
  }

  /// Sends the current device's FCM token to the backend so it knows where
  /// to deliver this agent's pushes. Safe to call every time the agent logs
  /// in or the app restores an existing session - the backend just
  /// overwrites whatever token was stored before (a token can also rotate
  /// on its own; see the refresh listener below).
  Future<void> registerTokenWithBackend() async {
    try {
      debugPrint('FCM calling getToken()...');
      final token = await FirebaseMessaging.instance.getToken().timeout(const Duration(seconds: 15));
      debugPrint('FCM getToken() returned: ${token ?? "NULL"}');
      if (token == null || token.isEmpty) return;
      await _apiService.registerDeviceToken(token, platform: defaultTargetPlatform.name.toLowerCase());
      debugPrint('FCM registerDeviceToken() succeeded');
    } catch (e) {
      // Never let a push-registration hiccup block login/app usage - this
      // is a nice-to-have, not a requirement to use the app.
      debugPrint('FCM token registration failed: $e');
    }

    FirebaseMessaging.instance.onTokenRefresh.listen((newToken) {
      _apiService.registerDeviceToken(newToken, platform: defaultTargetPlatform.name.toLowerCase()).catchError((e) {
        debugPrint('FCM token refresh registration failed: $e');
      });
    });
  }
}
