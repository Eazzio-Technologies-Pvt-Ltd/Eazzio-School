import 'dart:convert';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
}

class NotificationService {
  static final FlutterLocalNotificationsPlugin _notificationsPlugin =
      FlutterLocalNotificationsPlugin();
  static bool _initialized = false;
  static String? _currentToken;
  static void Function(Map<String, dynamic> data)? onNotificationTap;
  static void Function(String token)? onTokenUpdated;

  static const String _lastSeenNoticeKey = 'last_seen_notice_id';
  static const String _channelId = 'eazzio_school_alerts_v5';
  static const String _channelName = 'School Alerts';
  static const String _channelDesc =
      'Attendance updates, notices, and school circulars';

  /// Returns the latest cached FCM token (without exposing it in logs).
  static String? get currentToken => _currentToken;

  /// Masks an FCM token for safe debug logging.
  static String maskToken(String? token) {
    if (token == null || token.isEmpty) return '<empty>';
    if (token.length <= 12) return '***';
    return '${token.substring(0, 6)}...${token.substring(token.length - 4)} (len=${token.length})';
  }

  static Future<void> initialize() async {
    if (_initialized) return;

    await Firebase.initializeApp();
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

    const androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: androidSettings);

    await _notificationsPlugin.initialize(
      initSettings,
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        if (response.payload != null && response.payload!.isNotEmpty) {
          try {
            final decoded = jsonDecode(response.payload!);
            if (decoded is Map<String, dynamic>) {
              _handleTapData(decoded);
            }
          } catch (_) {
            _handleTapData(const {});
          }
        }
      },
    );

    final androidImpl = _notificationsPlugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    await androidImpl?.requestNotificationsPermission();

    const channel = AndroidNotificationChannel(
      _channelId,
      _channelName,
      description: _channelDesc,
      importance: Importance.high,
      playSound: true,
    );
    await androidImpl?.createNotificationChannel(channel);

    await FirebaseMessaging.instance.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      final notification = message.notification;
      if (notification != null) {
        showPushNotification(
          id: message.hashCode,
          title: notification.title ?? 'Eazzio School',
          body: notification.body ?? '',
          payload: message.data.isNotEmpty ? jsonEncode(message.data) : null,
        );
      }
    });

    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      _handleTapData(message.data);
    });

    final initialMessage = await FirebaseMessaging.instance.getInitialMessage();
    if (initialMessage != null) {
      _handleTapData(initialMessage.data);
    }

    _currentToken = await FirebaseMessaging.instance.getToken();
    if (kDebugMode) {
      debugPrint('🔔 [FCM TOKEN] ${maskToken(_currentToken)}');
    }

    FirebaseMessaging.instance.onTokenRefresh.listen((newToken) {
      _currentToken = newToken;
      if (kDebugMode) {
        debugPrint('🔔 [FCM TOKEN REFRESHED] ${maskToken(newToken)}');
      }
      onTokenUpdated?.call(newToken);
    });

    _initialized = true;
  }

  static void _handleTapData(Map<String, dynamic> data) {
    onNotificationTap?.call(data);
  }

  /// Resolves a target route path from notification payload data safely.
  static String? resolveRouteFromPayload(Map<String, dynamic> data) {
    final type = data['type']?.toString().toLowerCase();
    if (type == 'attendance') return '/student';
    if (type == 'notice' || type == 'notices') return '/student';
    return null;
  }

  /// Returns true if the latest notice has not yet been seen by the student
  static Future<bool> hasUnreadNotices(List<int> noticeIds) async {
    if (noticeIds.isEmpty) return false;
    final prefs = await SharedPreferences.getInstance();
    final lastSeenId = prefs.getInt(_lastSeenNoticeKey) ?? 0;
    final maxId = noticeIds.reduce((curr, next) => curr > next ? curr : next);
    return maxId > lastSeenId;
  }

  /// Marks all current notice IDs as seen
  static Future<void> markNoticesAsSeen(List<int> noticeIds) async {
    if (noticeIds.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    final maxId = noticeIds.reduce((curr, next) => curr > next ? curr : next);
    await prefs.setInt(_lastSeenNoticeKey, maxId);
  }

  /// Triggers a native system tray push notification if a new notice arrives
  static Future<void> showNotificationIfNew({
    required int id,
    required String title,
    required String body,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final lastSeenId = prefs.getInt(_lastSeenNoticeKey) ?? 0;

    if (id > lastSeenId) {
      await showPushNotification(
        id: id,
        title: title,
        body: body,
      );
    }
  }

  static Future<void> showPushNotification({
    required int id,
    required String title,
    required String body,
    String? payload,
  }) async {
    await initialize();

    const androidDetails = AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: _channelDesc,
      importance: Importance.high,
      priority: Priority.high,
      showWhen: true,
      playSound: true,
    );

    const notificationDetails =
        NotificationDetails(android: androidDetails);

    await _notificationsPlugin.show(
      id,
      title,
      body,
      notificationDetails,
      payload: payload,
    );
  }
}
