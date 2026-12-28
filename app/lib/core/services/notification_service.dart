import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class NotificationService {
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _isInitialized = false;

  bool get isInitialized => _isInitialized;

  Future<void> init() async {
    if (kIsWeb) return;
    try {
      const androidSettings =
          AndroidInitializationSettings('@mipmap/ic_launcher');
      const darwinSettings = DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      );
      const initSettings = InitializationSettings(
        android: androidSettings,
        iOS: darwinSettings,
        macOS: darwinSettings,
      );

      await _plugin.initialize(
        initSettings,
        onDidReceiveNotificationResponse: (response) {
          debugPrint('Notification clicked with payload: ${response.payload}');
        },
      );

      _isInitialized = true;
    } catch (e) {
      debugPrint(
          'NotificationService init error ($e). Notifications disabled.');
      _isInitialized = false;
    }
  }

  Future<bool> requestPermission() async {
    if (kIsWeb || !_isInitialized) return false;
    try {
      final androidPlatform = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (androidPlatform != null) {
        final granted = await androidPlatform.requestNotificationsPermission();
        return granted ?? false;
      }
      final iosPlatform = _plugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();
      if (iosPlatform != null) {
        final granted = await iosPlatform.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        );
        return granted ?? false;
      }
      return true;
    } catch (e) {
      debugPrint('Error requesting notification permission: $e');
      return false;
    }
  }

  /// Schedules (or refreshes) a recurring daily reminder so streaks don't lapse silently.
  Future<void> scheduleDailyStreakReminder() async {
    if (kIsWeb || !_isInitialized) return;

    const androidDetails = AndroidNotificationDetails(
      'streak_reminders',
      'Streak & Daily Reminders',
      channelDescription:
          'Notifications to remind you to keep your creative streak alive.',
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
    );
    const darwinDetails = DarwinNotificationDetails();
    const details = NotificationDetails(
      android: androidDetails,
      iOS: darwinDetails,
      macOS: darwinDetails,
    );

    try {
      await _plugin.cancel(1002);
      await _plugin.periodicallyShow(
        1002,
        'Keep your ReplyVibe streak alive',
        'Quick 30-second reply or caption keeps your daily XP streak burning.',
        RepeatInterval.daily,
        details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    } catch (e) {
      debugPrint('NotificationService scheduleDailyStreakReminder error: $e');
    }
  }

  Future<void> showStreakNotification({
    required String title,
    required String body,
    int id = 1001,
  }) async {
    if (kIsWeb || !_isInitialized) return;

    const androidDetails = AndroidNotificationDetails(
      'streak_reminders',
      'Streak & Daily Reminders',
      channelDescription:
          'Notifications to remind you to keep your creative streak alive.',
      importance: Importance.high,
      priority: Priority.high,
      showWhen: true,
    );

    const darwinDetails = DarwinNotificationDetails();
    const details = NotificationDetails(
      android: androidDetails,
      iOS: darwinDetails,
      macOS: darwinDetails,
    );
    try {
      await _plugin.show(id, title, body, details);
    } catch (e) {
      debugPrint('NotificationService show error: $e');
    }
  }

  Future<void> cancelAll() async {
    if (kIsWeb || !_isInitialized) return;
    try {
      await _plugin.cancelAll();
    } catch (e) {
      debugPrint('NotificationService cancelAll error: $e');
    }
  }
}
