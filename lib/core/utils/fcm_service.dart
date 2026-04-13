import 'dart:convert';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

// ─────────────────────────────────────────────────────────────────────────────
//  Background message handler — must be a top-level function
// ─────────────────────────────────────────────────────────────────────────────

@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // Firebase is already initialized in the isolate by the plugin.
  debugPrint('📨 FCM Background message: ${message.messageId}');
  debugPrint('   Payload: ${jsonEncode(message.data)}');
}

// ─────────────────────────────────────────────────────────────────────────────
//  FcmService
// ─────────────────────────────────────────────────────────────────────────────

/// Handles Firebase Cloud Messaging: initialization, token retrieval, and
/// notification display for high-priority (fall / high-severity) alerts.
///
/// **Setup required**: Place `google-services.json` (Android) and
/// `GoogleService-Info.plist` (iOS) in the respective native directories
/// before FCM push notifications will work in production.
class FcmService {
  FcmService._();

  static final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  /// Callback invoked when the user taps a notification from the background.
  /// Receives the `alertId` string from the notification payload.
  static void Function(String alertId)? onNotificationTap;

  // ── Android notification channel ─────────────────────────────────────────

  static const AndroidNotificationChannel _highPriorityChannel =
      AndroidNotificationChannel(
    'salamtak_high_priority',
    'تنبيهات الأولوية القصوى',
    description: 'إشعارات السلامة عالية الأولوية من Salamtak',
    importance: Importance.max,
    playSound: true,
    enableVibration: true,
  );

  // ── Public API ────────────────────────────────────────────────────────────

  /// Initializes Firebase, sets up the local notifications plugin, registers
  /// message handlers, and requests notification permissions.
  ///
  /// Safe to call when Firebase is not configured (no `google-services.json`):
  /// the error is caught and logged without crashing the app.
  static Future<void> init() async {
    try {
      await Firebase.initializeApp();
    } catch (e) {
      debugPrint('⚠️  Firebase init failed — google-services.json may be missing: $e');
      return; // FCM disabled; rest of app still works
    }

    // ── Local notifications setup ─────────────────────────────────────────
    const initSettings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      ),
    );

    await _localNotifications.initialize(
      initSettings,
      onDidReceiveNotificationResponse: _onLocalNotificationTap,
    );

    // Create the Android high-priority channel
    final androidPlugin = _localNotifications
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    await androidPlugin?.createNotificationChannel(_highPriorityChannel);

    // ── FCM permission (iOS / Android 13+) ────────────────────────────────
    final messaging = FirebaseMessaging.instance;
    await messaging.requestPermission(
      alert: true,
      sound: true,
      badge: true,
      provisional: false,
    );

    // ── Message handlers ──────────────────────────────────────────────────

    // Background handler (app is in background or terminated)
    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

    // Foreground handler
    FirebaseMessaging.onMessage.listen(_handleForegroundMessage);

    // Notification tap from background (app was backgrounded, not terminated)
    FirebaseMessaging.onMessageOpenedApp.listen(_handleNotificationTap);

    // Notification tap from terminated state
    final initialMessage = await messaging.getInitialMessage();
    if (initialMessage != null) {
      _handleNotificationTap(initialMessage);
    }

    debugPrint('✅ FcmService initialized');
  }

  /// Fetches (or creates) the device FCM registration token.
  ///
  /// Returns `null` if Firebase was not initialized (missing config files).
  static Future<String?> getToken() async {
    try {
      final token = await FirebaseMessaging.instance.getToken();
      debugPrint('📱 FCM Token: $token');
      return token;
    } catch (e) {
      debugPrint('⚠️  Could not get FCM token: $e');
      return null;
    }
  }

  // ── Private handlers ──────────────────────────────────────────────────────

  /// Shows a local banner when a high-priority message arrives in the foreground.
  static Future<void> _handleForegroundMessage(RemoteMessage message) async {
    debugPrint('📥 FCM Foreground message: ${message.messageId}');
    debugPrint('   Data: ${jsonEncode(message.data)}');

    final notification = message.notification;
    final alertId = message.data['alertId'] as String?;

    // Show a local notification for high-priority alerts (fall / high severity)
    final severity = message.data['severity'] as String?;
    final type     = message.data['type'] as String?;
    final isHighPriority = type?.toUpperCase() == 'FALL' ||
        severity?.toLowerCase() == 'high';

    if (notification != null && isHighPriority) {
      await _localNotifications.show(
        notification.hashCode,
        notification.title ?? 'تنبيه أمان — سلامتك',
        notification.body ?? 'تم اكتشاف حدث أمان يستوجب التدخل الفوري.',
        NotificationDetails(
          android: AndroidNotificationDetails(
            _highPriorityChannel.id,
            _highPriorityChannel.name,
            channelDescription: _highPriorityChannel.description,
            importance: Importance.max,
            priority: Priority.high,
            icon: '@mipmap/ic_launcher',
          ),
          iOS: const DarwinNotificationDetails(
            presentAlert: true,
            presentSound: true,
            presentBadge: true,
          ),
        ),
        payload: alertId,
      );
    }
  }

  /// Routes the user to the incident detail when a notification is tapped.
  static void _handleNotificationTap(RemoteMessage message) {
    final alertId = message.data['alertId'] as String?;
    debugPrint('🔔 FCM Notification tapped — alertId: $alertId');
    if (alertId != null && onNotificationTap != null) {
      onNotificationTap!(alertId);
    }
  }

  /// Called when the user taps a local notification (foreground banner).
  static void _onLocalNotificationTap(NotificationResponse response) {
    final alertId = response.payload;
    debugPrint('🔔 Local notification tapped — alertId: $alertId');
    if (alertId != null && onNotificationTap != null) {
      onNotificationTap!(alertId);
    }
  }
}
