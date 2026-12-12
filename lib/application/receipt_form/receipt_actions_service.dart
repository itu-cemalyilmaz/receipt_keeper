import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/receipt.dart';
import '../../domain/repositories/image_storage.dart';
import '../../domain/repositories/notification_scheduler.dart';
import '../../domain/repositories/receipt_repository.dart';
import '../providers/core_providers.dart';
import '../settings/settings_controller.dart';

/// Coordinates transactional receipt mutations across persistence, managed
/// image/PDF files, and scheduled local notifications.
class ReceiptActionsService {
  const ReceiptActionsService({
    required ReceiptRepository repository,
    required ImageStorage imageStorage,
    required NotificationScheduler notificationScheduler,
  }) : _repository = repository,
       _imageStorage = imageStorage,
       _notificationScheduler = notificationScheduler;

  final ReceiptRepository _repository;
  final ImageStorage _imageStorage;
  final NotificationScheduler _notificationScheduler;

  /// Creates or updates [receipt], persisting any newly selected primary image
  /// and extra attachments (photos / e-Archive PDFs), cleaning up removed
  /// files on edits, and rescheduling reminders.
  Future<Receipt> saveReceipt({
    required Receipt receipt,
    Receipt? previousReceipt,
    String? pendingImageSourcePath,
    bool removeExistingImage = false,
    List<String>? pendingAttachmentPaths,
    List<int> reminderLeadDays = const [30, 7, 1],
  }) async {
    final previousImagePath = previousReceipt?.imagePath;
    String? finalImagePath = receipt.imagePath;

    if (removeExistingImage) {
      finalImagePath = null;
    } else if (pendingImageSourcePath != null &&
        pendingImageSourcePath != previousImagePath) {
      finalImagePath = await _imageStorage.persistImage(
        sourcePath: pendingImageSourcePath,
        receiptId: receipt.id,
      );
    }

    final previousAttachments =
        previousReceipt?.attachmentPaths ?? const <String>[];
    final sourceAttachments = pendingAttachmentPaths ?? receipt.attachmentPaths;
    final persistedAttachments = <String>[];
    for (var i = 0; i < sourceAttachments.length; i++) {
      final path = sourceAttachments[i];
      if (previousAttachments.contains(path)) {
        persistedAttachments.add(path);
      } else {
        final stored = await _imageStorage.persistImage(
          sourcePath: path,
          receiptId: '${receipt.id}_att$i',
        );
        persistedAttachments.add(stored);
      }
    }

    final now = DateTime.now();
    final recordToSave = receipt.copyWith(
      imagePath: finalImagePath,
      clearImagePath: finalImagePath == null,
      attachmentPaths: persistedAttachments,
      createdAt: previousReceipt?.createdAt ?? now,
      updatedAt: now,
    );

    await _repository.save(recordToSave);

    // Clean up replaced/removed files only after persistence succeeds.
    if (previousImagePath != null && previousImagePath != finalImagePath) {
      await _imageStorage.deleteImage(previousImagePath);
    }
    for (final oldPath in previousAttachments) {
      if (!persistedAttachments.contains(oldPath)) {
        await _imageStorage.deleteImage(oldPath);
      }
    }

    try {
      await _notificationScheduler.scheduleExpiryReminders(
        recordToSave,
        leadDays: reminderLeadDays,
      );
    } catch (_) {
      // Do not fail persistence if OS notification scheduling is unavailable.
    }

    return recordToSave;
  }

  /// Atomically deletes [receipt] from persistence, removes its primary photo
  /// and all extra attachments from disk, and cancels all scheduled reminders.
  Future<void> deleteReceipt(Receipt receipt) async {
    await _repository.delete(receipt.id);
    for (final mediaPath in receipt.allMediaPaths) {
      await _imageStorage.deleteImage(mediaPath);
    }
    try {
      await _notificationScheduler.cancelReminders(receipt.id);
    } catch (_) {
      // Best-effort cancellation on unsupported platforms.
    }
  }
}

final receiptActionsProvider = Provider<ReceiptActionsService>((ref) {
  return ReceiptActionsService(
    repository: ref.watch(receiptRepositoryProvider),
    imageStorage: ref.watch(imageStorageProvider),
    notificationScheduler: ref.watch(notificationSchedulerProvider),
  );
});

/// Helper provider exposing current user reminder lead days for form saves.
final activeReminderLeadDaysProvider = Provider<List<int>>((ref) {
  return ref.watch(
    settingsControllerProvider.select((settings) => settings.reminderLeadDays),
  );
});
