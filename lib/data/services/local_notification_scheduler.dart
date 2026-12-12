import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:intl/intl.dart';
import 'package:timezone/data/latest_10y.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../../core/utils/stable_hash.dart';
import '../../domain/entities/receipt.dart';
import '../../domain/repositories/notification_scheduler.dart';

/// Platform-backed [NotificationScheduler] using `flutter_local_notifications`,
/// lazy 10-year IANA timezone initialization, deterministic FNV-1a IDs, and
/// deep-link payloads.
class LocalNotificationScheduler implements NotificationScheduler {
  LocalNotificationScheduler({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  static const String _channelId = 'warranty_expiry';
  static const String _channelName = 'Warranty Expiry Reminders';
  static const String _channelDescription =
      'Notifications reminding you before product warranties expire.';

  final FlutterLocalNotificationsPlugin _plugin;
  final StreamController<String> _tapController =
      StreamController<String>.broadcast();
  Future<void>? _initFuture;
  Future<void>? _tzInitFuture;
  bool _initialized = false;
  bool _tzInitialized = false;
  String? _initialPayload;

  @override
  Stream<String> get notificationTaps => _tapController.stream;

  @override
  Future<void> initialize() {
    if (_initialized) return Future<void>.value();
    return _initFuture ??= _doInitialize();
  }

  Future<void> _doInitialize() async {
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

    await _plugin.initialize(
      initSettings,
      onDidReceiveNotificationResponse: _handleNotificationResponse,
    );

    try {
      final launchDetails = await _plugin.getNotificationAppLaunchDetails();
      if (launchDetails?.didNotificationLaunchApp ?? false) {
        final payload = launchDetails?.notificationResponse?.payload;
        if (payload != null && payload.isNotEmpty) {
          _initialPayload = payload;
        }
      }
    } catch (_) {
      // Launch details may not be supported on desktop test targets.
    }

    _initialized = true;
  }

  /// Lazily loads the compact 10-year timezone database only when reminders
  /// are actually scheduled, keeping cold app startup fast.
  Future<void> _ensureTimezoneInitialized() {
    if (_tzInitialized) return Future<void>.value();
    return _tzInitFuture ??= _doInitTimezone();
  }

  Future<void> _doInitTimezone() async {
    tz_data.initializeTimeZones();
    try {
      final timezoneName = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(timezoneName));
    } catch (_) {
      tz.setLocalLocation(tz.UTC);
    }
    _tzInitialized = true;
  }

  void _handleNotificationResponse(NotificationResponse response) {
    final payload = response.payload;
    if (payload != null && payload.isNotEmpty) {
      _tapController.add(payload);
    }
  }

  @override
  Future<String?> getInitialNotificationReceiptId() async {
    if (!_initialized) {
      await initialize();
    }
    final payload = _initialPayload;
    _initialPayload = null;
    return payload;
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
    List<int> leadDays = const [30, 7, 1],
  }) async {
    await Future.wait([initialize(), _ensureTimezoneInitialized()]);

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
        '${receipt.title} warranty expires on $formattedExpiry ($daysBefore d left).',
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

    await Future.wait([
      for (final daysBefore in leadDays)
        _plugin.cancel(stableNotificationId(receiptId, tierOffset: daysBefore)),
    ]);
  }
}
