import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

class NotificationService {
  static final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  static bool _initialized = false;

  static Future<void> initialize() async {
    if (_initialized) return;
    try {
      tz.initializeTimeZones();
      const android = AndroidInitializationSettings('@mipmap/ic_launcher');
      await _plugin.initialize(const InitializationSettings(android: android));
      _initialized = true;
    } catch (_) {}
  }

  static Future<bool> requestPermission() async {
    try {
      await initialize();
      final androidImpl = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      final granted = await androidImpl?.requestNotificationsPermission();
      return granted ?? true;
    } catch (_) {
      return false;
    }
  }

  static Future<void> showInstant({required String title, required String body}) async {
    try {
      await initialize();
      await requestPermission();
      const details = NotificationDetails(
        android: AndroidNotificationDetails(
          'mizan_alerts_v5',
          'Mizan AI Alerts',
          channelDescription: 'Important financial alerts and reminders',
          importance: Importance.max,
          priority: Priority.high,
          playSound: true,
          enableVibration: true,
        ),
      );
      await _plugin.show(DateTime.now().millisecondsSinceEpoch.remainder(100000), title, body, details);
    } catch (_) {}
  }

  static Future<void> scheduleDailyReminder({required bool enabled, int hour = 21, bool isAr = true}) async {
    try {
      await initialize();
      await _plugin.cancel(1001);
      if (!enabled) return;
      await requestPermission();

      final now = tz.TZDateTime.now(tz.local);
      var scheduled = tz.TZDateTime(tz.local, now.year, now.month, now.day, hour, 0);
      if (scheduled.isBefore(now)) scheduled = scheduled.add(const Duration(days: 1));

      const details = NotificationDetails(
        android: AndroidNotificationDetails(
          'mizan_daily_v5',
          'Daily Expense Reminder',
          channelDescription: 'Offline daily reminder to log expenses in Mizan AI',
          importance: Importance.high,
          priority: Priority.high,
        ),
      );

      await _plugin.zonedSchedule(
        1001,
        isAr ? 'تذكير ميزان AI اليومي' : 'Mizan AI Daily Check-in',
        isAr ? 'سجّل مصاريفك النهارده في 10 ثواني وحافظ على سلسلة التزامك.' : 'Log today\'s expenses in 10 seconds to keep your streak alive.',
        scheduled,
        details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    } catch (_) {}
  }
}
