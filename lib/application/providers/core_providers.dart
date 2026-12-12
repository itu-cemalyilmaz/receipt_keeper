import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_ce/hive.dart';

import '../../data/local/hive_init.dart';
import '../../data/local/hive_receipt_repository.dart';
import '../../data/local/hive_settings_repository.dart';
import '../../data/local/receipt_hive_model.dart';
import '../../data/services/local_notification_scheduler.dart';
import '../../data/services/mlkit_ocr_engine.dart';
import '../../data/services/receipt_image_processor.dart';
import '../../data/services/warranty_pdf_service.dart';
import '../../data/storage/backup_archive_service.dart';
import '../../data/storage/local_image_storage.dart';
import '../../domain/repositories/image_storage.dart';
import '../../domain/repositories/notification_scheduler.dart';
import '../../domain/repositories/ocr_engine.dart';
import '../../domain/repositories/receipt_repository.dart';
import '../../domain/repositories/settings_repository.dart';

/// Exposes the opened Hive CE box for receipts.
final receiptsBoxProvider = Provider<Box<ReceiptHiveModel>>(
  (_) => Hive.box<ReceiptHiveModel>(receiptsBoxName),
);

/// Exposes the opened Hive CE box for user settings.
final settingsBoxProvider = Provider<Box<dynamic>>(
  (_) => Hive.box<dynamic>(appSettingsBoxName),
);

/// Provides the persistence repository implementation.
final receiptRepositoryProvider = Provider<ReceiptRepository>((ref) {
  final box = ref.watch(receiptsBoxProvider);
  return HiveReceiptRepository(box);
});

/// Provides user settings persistence.
final settingsRepositoryProvider = Provider<SettingsRepository>((ref) {
  final box = ref.watch(settingsBoxProvider);
  return HiveSettingsRepository(box);
});

/// Provides managed receipt image and attachment storage.
final imageStorageProvider = Provider<ImageStorage>((_) => LocalImageStorage());

/// Provides the local notification scheduler (overridden in `main.dart` with
/// the initialized singleton instance).
final notificationSchedulerProvider = Provider<NotificationScheduler>(
  (_) => LocalNotificationScheduler(),
);

/// Provides the on-device OCR engine and closes native resources on disposal.
final ocrEngineProvider = Provider<OcrEngine>((ref) {
  final engine = MlKitOcrEngine();
  ref.onDispose(engine.dispose);
  return engine;
});

/// Provides SHA-256 verified and AES-256-GCM encrypted ZIP backup export/restore.
final backupArchiveServiceProvider = Provider<BackupArchiveService>((ref) {
  return BackupArchiveService(
    repository: ref.watch(receiptRepositoryProvider),
    imageStorage: ref.watch(imageStorageProvider),
    notificationScheduler: ref.watch(notificationSchedulerProvider),
  );
});

/// Provides offline A4 warranty PDF generation for sharing.
final warrantyPdfServiceProvider = Provider<WarrantyPdfService>(
  (_) => WarrantyPdfService(),
);

/// Provides isolate-offloaded receipt image rotation, margin trimming, and
/// high-contrast OCR enhancement.
final receiptImageProcessorProvider = Provider<ReceiptImageProcessor>(
  (_) => ReceiptImageProcessor(),
);
