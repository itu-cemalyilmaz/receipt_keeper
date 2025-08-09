import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import 'package:intl/intl.dart';
import '../data/models/receipt.dart';

class NotificationService {
  final _plugin = FlutterLocalNotificationsPlugin();

  Future<void> init() async {
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    tz.initializeTimeZones();
    await _plugin.initialize(const InitializationSettings(android: android));
  }

  /// Garanti bitimine 7 gün kala bildirim planlar
  Future<void> scheduleExpiry(Receipt r) async {
    final when = tz.TZDateTime.from(
      r.expiryDate.subtract(const Duration(days: 7)),
      tz.local,
    );

    await _plugin.zonedSchedule(
      r.id.hashCode,
      'Garanti süresi yaklaşıyor',
      '${r.title} garantisi ${DateFormat.yMd().format(r.expiryDate)} tarihinde sona eriyor.',
      when,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'expiry',
          'Expiry',
          importance: Importance.max,
          priority: Priority.high,
        ),
      ),
      androidAllowWhileIdle: true,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
    );
  }
}
