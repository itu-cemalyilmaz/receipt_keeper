import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:receipt_keeper/application/receipt_form/receipt_actions_service.dart';
import 'package:receipt_keeper/domain/entities/receipt.dart';
import 'package:receipt_keeper/domain/repositories/image_storage.dart';
import 'package:receipt_keeper/domain/repositories/notification_scheduler.dart';
import 'package:receipt_keeper/domain/repositories/receipt_repository.dart';

class _MockReceiptRepository extends Mock implements ReceiptRepository {}

class _MockImageStorage extends Mock implements ImageStorage {}

class _MockNotificationScheduler extends Mock
    implements NotificationScheduler {}

void main() {
  late _MockReceiptRepository repository;
  late _MockImageStorage imageStorage;
  late _MockNotificationScheduler scheduler;
  late ReceiptActionsService service;

  setUpAll(() {
    registerFallbackValue(
      Receipt(
        id: 'fallback',
        title: 'Fallback',
        purchaseDate: DateTime(2025, 1, 1),
        warrantyMonths: 12,
      ),
    );
  });

  setUp(() {
    repository = _MockReceiptRepository();
    imageStorage = _MockImageStorage();
    scheduler = _MockNotificationScheduler();
    service = ReceiptActionsService(
      repository: repository,
      imageStorage: imageStorage,
      notificationScheduler: scheduler,
    );

    when(() => repository.save(any())).thenAnswer((_) async {});
    when(() => repository.delete(any())).thenAnswer((_) async {});
    when(() => imageStorage.deleteImage(any())).thenAnswer((_) async {});
    when(
      () => scheduler.scheduleExpiryReminders(
        any(),
        leadDays: any(named: 'leadDays'),
      ),
    ).thenAnswer((_) async {});
    when(
      () => scheduler.cancelReminders(any(), leadDays: any(named: 'leadDays')),
    ).thenAnswer((_) async {});
  });

  test(
    'saveReceipt persists new image, deletes replaced image, and schedules reminders',
    () async {
      final existing = Receipt(
        id: 'rec-1',
        title: 'Old Title',
        purchaseDate: DateTime(2025, 1, 1),
        warrantyMonths: 24,
        imagePath: '/app/receipt_images/old.jpg',
      );
      when(
        () => imageStorage.persistImage(
          sourcePath: '/cache/new.jpg',
          receiptId: 'rec-1',
        ),
      ).thenAnswer((_) async => '/app/receipt_images/new.jpg');

      final saved = await service.saveReceipt(
        receipt: existing.copyWith(title: 'New Title'),
        previousReceipt: existing,
        pendingImageSourcePath: '/cache/new.jpg',
        reminderLeadDays: const [30, 7],
      );

      expect(saved.imagePath, '/app/receipt_images/new.jpg');
      verify(() => repository.save(any())).called(1);
      verify(
        () => imageStorage.deleteImage('/app/receipt_images/old.jpg'),
      ).called(1);
      verify(
        () => scheduler.scheduleExpiryReminders(any(), leadDays: const [30, 7]),
      ).called(1);
    },
  );

  test(
    'deleteReceipt atomically removes record, managed image, and reminders',
    () async {
      final receipt = Receipt(
        id: 'rec-2',
        title: 'Espresso Machine',
        purchaseDate: DateTime(2025, 3, 10),
        warrantyMonths: 24,
        imagePath: '/app/receipt_images/rec-2.jpg',
      );

      await service.deleteReceipt(receipt);

      verify(() => repository.delete('rec-2')).called(1);
      verify(
        () => imageStorage.deleteImage('/app/receipt_images/rec-2.jpg'),
      ).called(1);
      verify(() => scheduler.cancelReminders('rec-2')).called(1);
    },
  );
}
