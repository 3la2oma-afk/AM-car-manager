import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// تذكيرات تظهر والتطبيق مغلق: نسخ احتياطي أسبوعي وتغيير الزيت.
class Reminders {
  static const int _backupId = 1;
  static const int _oilId = 2;
  static const int backupDays = 7;

  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;

  static Future<void> init() async {
    try {
      await _plugin.initialize(const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ));
      _ready = true;
      await _plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
    } catch (_) {}
  }

  static Future<void> _repeat(
      int id, RepeatInterval interval, String title, String body) async {
    await _plugin.periodicallyShow(
      id,
      title,
      body,
      interval,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'am_reminders',
          'تذكيرات A.M',
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    );
  }

  static Future<bool> _isPending(int id) async =>
      (await _plugin.pendingNotificationRequests()).any((n) => n.id == id);

  /// لا يعيد الجدولة إن كانت موجودة، كي لا يتأجل الموعد بكل فتح للتطبيق.
  static Future<void> sync({required bool oilDue}) async {
    if (!_ready) return;
    try {
      if (!await _isPending(_backupId)) {
        await _repeat(_backupId, RepeatInterval.weekly, 'تذكير أسبوعي',
            'خذ نسخة احتياطية وحدّث عداد سيارتك');
      }
      if (!oilDue) {
        await _plugin.cancel(_oilId);
      } else if (!await _isPending(_oilId)) {
        await _repeat(_oilId, RepeatInterval.daily, 'تغيير الزيت',
            'حان أو اقترب موعد تغيير زيت سيارتك');
      }
    } catch (_) {}
  }

  static Future<bool> backupOverdue(SharedPreferences prefs) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final last = prefs.getInt('lastBackup');
    if (last == null) {
      await prefs.setInt('lastBackup', now);
      return false;
    }
    return now - last >= const Duration(days: backupDays).inMilliseconds;
  }

  static Future<void> backupDone(SharedPreferences prefs) async {
    await prefs.setInt('lastBackup', DateTime.now().millisecondsSinceEpoch);
    if (!_ready) return;
    try {
      await _plugin.cancel(_backupId);
      await _repeat(_backupId, RepeatInterval.weekly, 'تذكير أسبوعي',
          'خذ نسخة احتياطية وحدّث عداد سيارتك');
    } catch (_) {}
  }
}
