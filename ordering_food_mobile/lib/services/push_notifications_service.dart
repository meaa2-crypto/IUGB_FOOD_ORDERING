import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:provider/provider.dart';
import 'dart:convert';

import '../api/api_client.dart';
import '../providers/order_tracking_provider.dart';
import '../screens/my_orders_screen.dart';
import '../screens/order_tracking_screen.dart';
import '../screens/wallet_screen.dart';

class PushNotificationsService {
  PushNotificationsService({required ApiClient api}) : _api = api;

  final ApiClient _api;

  final FlutterLocalNotificationsPlugin _local =
      FlutterLocalNotificationsPlugin();
  static const String _channelId = 'iugb_orders';
  static const String _channelName = 'IUGB Orders';

  GlobalKey<NavigatorState>? _navigatorKey;
  void setNavigatorKey(GlobalKey<NavigatorState> key) {
    _navigatorKey = key;
  }

  // For web push notifications. This must match the Web Push certificate key
  // (VAPID key) from Firebase Console -> Project settings -> Cloud Messaging.
  static const String _webVapidKey = String.fromEnvironment(
    'FCM_WEB_VAPID_KEY',
  );

  Future<void> initAndRegister() async {
    final messaging = FirebaseMessaging.instance;

    try {
      final perm = await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      if (kDebugMode) {
        debugPrint('FCM permission: ${perm.authorizationStatus.name}');
      }

      final token = await messaging.getToken(
        vapidKey: kIsWeb && _webVapidKey.isNotEmpty ? _webVapidKey : null,
      );
      if (kDebugMode) {
        debugPrint(
          'FCM token: ${token == null ? "<null>" : token.substring(0, token.length.clamp(0, 16))}...',
        );
      }
      if (token != null && token.isNotEmpty) {
        final res = await _api.dio.post(
          '/api/push/register-token',
          data: {
            'token': token,
            'platform': kIsWeb ? 'web' : defaultTargetPlatform.name,
          },
        );
        if (kDebugMode) {
          debugPrint('FCM register-token status: ${res.statusCode}');
        }
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('FCM init/register failed: $e');
      }
      // best-effort
    }

    try {
      await _initLocalNotifications();
    } catch (_) {
      // best-effort
    }

    FirebaseMessaging.onMessage.listen(_handleForeground);
    FirebaseMessaging.onMessageOpenedApp.listen(_handleTap);

    try {
      final initial = await messaging.getInitialMessage();
      if (initial != null) {
        _handleTap(initial);
      }
    } catch (_) {
      // best-effort
    }

    messaging.onTokenRefresh.listen((newToken) async {
      if (newToken.isEmpty) return;
      try {
        await _api.dio.post(
          '/api/push/register-token',
          data: {
            'token': newToken,
            'platform': kIsWeb ? 'web' : defaultTargetPlatform.name,
          },
        );
      } catch (_) {
        // best-effort
      }
    });
  }

  Future<void> _initLocalNotifications() async {
    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );
    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    await _local.initialize(
      const InitializationSettings(android: androidSettings, iOS: iosSettings),
      onDidReceiveNotificationResponse: (details) {
        final payload = details.payload;
        if (payload == null || payload.isEmpty) return;
        _navigateFromPayload(payload);
      },
    );

    await _local
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(
          const AndroidNotificationChannel(
            _channelId,
            _channelName,
            description: 'IUGB Order Notifications',
            importance: Importance.high,
            playSound: true,
          ),
        );
  }

  Future<void> _handleForeground(RemoteMessage message) async {
    final notification = message.notification;
    if (notification == null) return;

    final androidDetails = AndroidNotificationDetails(
      _channelId,
      _channelName,
      importance: Importance.high,
      priority: Priority.high,
      icon: '@mipmap/ic_launcher',
      styleInformation: BigTextStyleInformation(notification.body ?? ''),
    );

    await _local.show(
      message.hashCode,
      notification.title,
      notification.body,
      NotificationDetails(android: androidDetails),
      payload: message.data.isEmpty ? '' : jsonEncode(message.data),
    );
  }

  Future<void> showLocalNotification({
    required String title,
    required String body,
    String? payload,
  }) async {
    const androidDetails = AndroidNotificationDetails(
      _channelId,
      _channelName,
      importance: Importance.high,
      priority: Priority.high,
      icon: '@mipmap/ic_launcher',
    );
    const iosDetails = DarwinNotificationDetails(
      presentSound: true,
      presentAlert: true,
      presentBadge: true,
    );

    await _local.show(
      DateTime.now().millisecondsSinceEpoch.remainder(100000),
      title,
      body,
      const NotificationDetails(android: androidDetails, iOS: iosDetails),
      payload: payload,
    );
  }

  void _handleTap(RemoteMessage message) {
    if (message.data.isEmpty) return;
    _navigateFromMessageData(message.data);
  }

  void _navigateFromPayload(String payload) {
    try {
      final decoded = jsonDecode(payload);
      if (decoded is Map) {
        _navigateFromMessageData(decoded);
      }
    } catch (_) {
      // best-effort
    }
  }

  void _navigateFromMessageData(Map data) {
    final nav = _navigatorKey?.currentState;
    if (nav == null) return;

    final type = data['type']?.toString();
    final orderId = data['orderId']?.toString();

    if (type == 'wallet_topup') {
      nav.push(MaterialPageRoute(builder: (_) => const WalletScreen()));
      return;
    }

    if ((type == 'order_update' || type == 'delivery_update') &&
        orderId != null && orderId.isNotEmpty) {
      try {
        nav.context.read<OrderTrackingProvider>().start(orderId);
      } catch (_) {
        // best-effort
      }
      nav.push(MaterialPageRoute(builder: (_) => const OrderTrackingScreen()));
      return;
    }

    nav.push(MaterialPageRoute(builder: (_) => const MyOrdersScreen()));
  }

  Future<void> unregisterCurrentToken() async {
    final token = await FirebaseMessaging.instance.getToken(
      vapidKey: kIsWeb && _webVapidKey.isNotEmpty ? _webVapidKey : null,
    );
    if (token == null || token.isEmpty) return;

    try {
      await _api.dio.post('/api/push/unregister-token', data: {'token': token});
    } catch (_) {
      // best-effort
    }
  }
}
