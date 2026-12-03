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

  static Future<void> requestPermission() async {
    try {
      await _plugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
    } catch (_) {}
  }

  static Future<void> showInstant({required String title, required String body}) async {
    try {
      await initialize();
      const details = NotificationDetails(
        android: AndroidNotificationDetails('mizan_alerts', 'Mizan AI Alerts', importance: Importance.high, priority: Priority.high),
      );
      await _plugin.show(DateTime.now().millisecondsSinceEpoch ~/ 1000, title, body, details);
    } catch (_) {}
  }

  static Future<void> scheduleDailyReminder({required bool enabled, int hour = 21, bool isAr = true}) async {
    try {
      await initialize();
      await _plugin.cancel(1001);
      if (!enabled) return;

      final now = tz.TZDateTime.now(tz.local);
      var scheduled = tz.TZDateTime(tz.local, now.year, now.month, now.day, hour, 0);
      if (scheduled.isBefore(now)) scheduled = scheduled.add(const Duration(days: 1));

      const details = NotificationDetails(
        android: AndroidNotificationDetails('mizan_daily_reminder', 'Daily Expense Reminder', importance: Importance.defaultImportance, priority: Priority.defaultPriority),
      );

      await _plugin.zonedSchedule(
        1001,
        isAr ? 'تذكير ميزان AI اليومي' : 'Mizan AI Daily Check-in',
        isAr ? 'سجّل مصاريفك النهارده في 10 ثواني وحافظ على سلسلة التزامك.' : 'Log today\'s expenses to keep your streak alive.',
        scheduled,
        details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    } catch (_) {}
  }
}
