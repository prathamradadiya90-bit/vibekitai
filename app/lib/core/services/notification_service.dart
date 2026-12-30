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
  Future<void> scheduleDailyStreakReminder() => scheduleSmartDailyReminder(
        currentStreak: 0,
        checkedInToday: false,
      );

  /// Updates the daily local reminder with streak-aware, rotating copy tailored
  /// to whether the user has already checked in today and how close they are to
  /// their next free-credit milestone.
  Future<void> scheduleSmartDailyReminder({
    required int currentStreak,
    required bool checkedInToday,
    int? nextMilestoneDaysLeft,
    int? nextMilestoneCredits,
  }) async {
    if (kIsWeb || !_isInitialized) return;

    final dayIndex = DateTime.now().toUtc().difference(DateTime.utc(2026)).inDays.abs();
    late final String title;
    late final String body;

    if (checkedInToday) {
      title = currentStreak > 0
          ? 'Your ${currentStreak + 1}-day streak awaits ✨'
          : 'Your 3 free AI replies are ready ✨';
      body = 'Paste a chat or try today\'s Daily Spark (+25 XP).';
    } else if (currentStreak > 0) {
      final rewardHint = (nextMilestoneDaysLeft != null &&
              nextMilestoneDaysLeft > 0 &&
              nextMilestoneCredits != null &&
              nextMilestoneCredits > 0)
          ? ' ($nextMilestoneDaysLeft day${nextMilestoneDaysLeft == 1 ? '' : 's'} to +$nextMilestoneCredits free credit)'
          : '';
      title = 'Don\'t lose your $currentStreak-day streak 🔥';
      body = '1 quick reply keeps it alive$rewardHint.';
    } else {
      const hooks = [
        (
          'Got a text you\'re overthinking?',
          'Run a 5-second Vibe Check or draft 3 sharp replies.'
        ),
        (
          'Today\'s Daily Spark (+25 XP) is live ⚡',
          'Take today\'s 30-second creative prompt and start a streak.'
        ),
        (
          'Your 3 free AI replies reset ✨',
          'Try Witty, Flirty, Savage, or Hinglish replies in one tap.'
        ),
        (
          'Green flag or mixed signal? 🚩',
          'Paste any chat to decode the vibe and grab a Story card.'
        ),
      ];
      final pick = hooks[dayIndex % hooks.length];
      title = pick.$1;
      body = pick.$2;
    }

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
        title,
        body,
        RepeatInterval.daily,
        details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    } catch (e) {
      debugPrint('NotificationService scheduleSmartDailyReminder error: $e');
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
