import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:intl/intl.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../../core/utils/stable_hash.dart';
import '../../domain/entities/receipt.dart';
import '../../domain/repositories/notification_scheduler.dart';

/// Platform-backed [NotificationScheduler] using `flutter_local_notifications`
/// and IANA device timezone resolution.
class LocalNotificationScheduler implements NotificationScheduler {
  LocalNotificationScheduler({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  static const String _channelId = 'warranty_expiry';
  static const String _channelName = 'Warranty Expiry Reminders';
  static const String _channelDescription =
      'Notifications reminding you before product warranties expire.';

  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;

  @override
  Future<void> initialize() async {
    if (_initialized) return;

    tz_data.initializeTimeZones();
    await _configureLocalTimezone();

    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );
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

    await _plugin.initialize(initSettings);
    _initialized = true;
  }

  Future<void> _configureLocalTimezone() async {
    try {
      final timezoneName = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(timezoneName));
    } catch (_) {
      // Fallback to UTC if timezone lookup is unavailable (e.g., headless tests).
      tz.setLocalLocation(tz.UTC);
    }
  }

  @override
  Future<bool> requestPermissions() async {
    if (!_initialized) {
      await initialize();
    }

    if (kIsWeb) return false;

    final androidPlugin = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (androidPlugin != null) {
      final granted = await androidPlugin.requestNotificationsPermission();
      return granted ?? false;
    }

    final iosPlugin = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    if (iosPlugin != null) {
      final granted = await iosPlugin.requestPermissions(
        alert: true,
        badge: true,
        sound: true,
      );
      return granted ?? false;
    }

    return true;
  }

  @override
  Future<void> scheduleExpiryReminders(
    Receipt receipt, {
    List<int> leadDays = const [7],
  }) async {
    if (!_initialized) {
      await initialize();
    }

    await cancelReminders(receipt.id);

    final now = tz.TZDateTime.now(tz.local);
    final expiry = receipt.expiryDate;
    final formattedExpiry = DateFormat.yMMMd().format(expiry);

    for (final daysBefore in leadDays) {
      final reminderDate = expiry.subtract(Duration(days: daysBefore));
      final scheduledTime = tz.TZDateTime(
        tz.local,
        reminderDate.year,
        reminderDate.month,
        reminderDate.day,
        9,
      );

      // Guard against scheduling timestamps in the past.
      if (!scheduledTime.isAfter(now)) {
        continue;
      }

      final notificationId = stableNotificationId(
        receipt.id,
        tierOffset: daysBefore,
      );

      await _plugin.zonedSchedule(
        notificationId,
        'Warranty expiring soon',
        '${receipt.title} warranty expires on $formattedExpiry.',
        scheduledTime,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            _channelId,
            _channelName,
            channelDescription: _channelDescription,
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: DarwinNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        payload: receipt.id,
      );
    }
  }

  @override
  Future<void> cancelReminders(
    String receiptId, {
    List<int> leadDays = const [30, 7, 1],
  }) async {
    if (!_initialized) return;

    for (final daysBefore in leadDays) {
      final notificationId = stableNotificationId(
        receiptId,
        tierOffset: daysBefore,
      );
      await _plugin.cancel(notificationId);
    }
  }
}
