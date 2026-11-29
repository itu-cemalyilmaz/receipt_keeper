import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'application/providers/core_providers.dart';
import 'data/local/hive_init.dart';
import 'data/services/local_notification_scheduler.dart';
import 'data/storage/local_image_storage.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final hive = await initHive();
  final notificationScheduler = LocalNotificationScheduler();
  try {
    await notificationScheduler.initialize();
    await notificationScheduler.requestPermissions();
  } catch (_) {
    // Allow app startup even on platforms without local notification plugins.
  }

  // Best-effort startup garbage collection for unreferenced cached receipt images.
  final imageStorage = LocalImageStorage();
  final referencedPaths = hive.receiptsBox.values
      .map((model) => model.imagePath)
      .whereType<String>()
      .toSet();
  unawaited(
    imageStorage.purgeOrphanedImages(referencedPaths).catchError((_) => 0),
  );

  runApp(
    ProviderScope(
      overrides: [
        receiptsBoxProvider.overrideWithValue(hive.receiptsBox),
        settingsBoxProvider.overrideWithValue(hive.settingsBox),
        imageStorageProvider.overrideWithValue(imageStorage),
        notificationSchedulerProvider.overrideWithValue(notificationScheduler),
      ],
      child: const ReceiptKeeperApp(),
    ),
  );
}
