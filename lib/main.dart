import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'application/providers/core_providers.dart';
import 'core/router/app_router.dart';
import 'data/local/hive_init.dart';
import 'data/services/local_notification_scheduler.dart';
import 'data/storage/local_image_storage.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Only await essential local persistence before drawing the first frame.
  final hive = await initHive();
  final notificationScheduler = LocalNotificationScheduler();
  final imageStorage = LocalImageStorage();

  runApp(
    ProviderScope(
      overrides: [
        showSplashOnLaunchProvider.overrideWithValue(true),
        receiptsBoxProvider.overrideWithValue(hive.receiptsBox),
        settingsBoxProvider.overrideWithValue(hive.settingsBox),
        imageStorageProvider.overrideWithValue(imageStorage),
        notificationSchedulerProvider.overrideWithValue(notificationScheduler),
      ],
      child: const ReceiptKeeperApp(),
    ),
  );

  // Defer notification setup, permissions, and orphan image GC until after
  // the first UI frame so cold launch feels instantaneous.
  WidgetsBinding.instance.addPostFrameCallback((_) {
    unawaited(
      _runDeferredStartupTasks(hive, notificationScheduler, imageStorage),
    );
  });
}

Future<void> _runDeferredStartupTasks(
  HiveBootstrapResult hive,
  LocalNotificationScheduler notificationScheduler,
  LocalImageStorage imageStorage,
) async {
  try {
    await notificationScheduler.initialize();
    await notificationScheduler.requestPermissions();
  } catch (_) {
    // Allow normal operation on platforms without local notification plugins.
  }

  final referencedPaths = <String>{
    for (final model in hive.receiptsBox.values) ...[
      if (model.imagePath != null && model.imagePath!.isNotEmpty)
        model.imagePath!,
      if (model.attachmentPaths != null) ...model.attachmentPaths!,
    ],
  };
  try {
    await imageStorage.purgeOrphanedImages(referencedPaths);
  } catch (_) {
    // Best-effort background cleanup.
  }
}
