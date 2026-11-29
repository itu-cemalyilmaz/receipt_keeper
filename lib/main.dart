import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'application/providers/core_providers.dart';
import 'data/local/hive_init.dart';
import 'data/services/local_notification_scheduler.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final receiptsBox = await initHive();
  final notificationScheduler = LocalNotificationScheduler();
  try {
    await notificationScheduler.initialize();
    await notificationScheduler.requestPermissions();
  } catch (_) {
    // Allow app startup even on platforms without local notification plugins.
  }

  runApp(
    ProviderScope(
      overrides: [
        receiptsBoxProvider.overrideWithValue(receiptsBox),
        notificationSchedulerProvider.overrideWithValue(notificationScheduler),
      ],
      child: const ReceiptKeeperApp(),
    ),
  );
}
