import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:mocktail/mocktail.dart';
import 'package:path/path.dart' as p;
import 'package:receipt_keeper/data/local/hive_init.dart';
import 'package:receipt_keeper/data/local/hive_receipt_repository.dart';
import 'package:receipt_keeper/data/storage/backup_archive_service.dart';
import 'package:receipt_keeper/data/storage/local_image_storage.dart';
import 'package:receipt_keeper/domain/entities/backup_models.dart';
import 'package:receipt_keeper/domain/entities/receipt.dart';
import 'package:receipt_keeper/domain/entities/receipt_category.dart';
import 'package:receipt_keeper/domain/repositories/notification_scheduler.dart';

class _MockNotificationScheduler extends Mock
    implements NotificationScheduler {}

void main() {
  late Directory tempRoot;
  late Directory docsDir;
  late Directory exportDir;
  late HiveReceiptRepository repository;
  late LocalImageStorage imageStorage;
  late _MockNotificationScheduler scheduler;
  late BackupArchiveService backupService;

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

  setUp(() async {
    tempRoot = await Directory.systemTemp.createTemp('receipt_backup_test_');
    final hiveDir = await Directory(p.join(tempRoot.path, 'hive')).create();
    docsDir = await Directory(p.join(tempRoot.path, 'docs')).create();
    exportDir = await Directory(p.join(tempRoot.path, 'exports')).create();

    final bootstrap = await initHive(testDirectoryPath: hiveDir.path);
    repository = HiveReceiptRepository(bootstrap.receiptsBox);
    imageStorage = LocalImageStorage(
      baseDirectoryProvider: () async => docsDir,
    );
    scheduler = _MockNotificationScheduler();

    when(
      () => scheduler.scheduleExpiryReminders(
        any(),
        leadDays: any(named: 'leadDays'),
      ),
    ).thenAnswer((_) async {});

    backupService = BackupArchiveService(
      repository: repository,
      imageStorage: imageStorage,
      notificationScheduler: scheduler,
      tempDirectoryProvider: () async => exportDir,
    );
  });

  tearDown(() async {
    await Hive.close();
    if (await tempRoot.exists()) {
      await tempRoot.delete(recursive: true);
    }
  });

  Future<String> createSamplePhoto(String name, List<int> bytes) async {
    final src = File(p.join(tempRoot.path, name));
    await src.writeAsBytes(bytes, flush: true);
    return imageStorage.persistImage(sourcePath: src.path, receiptId: name);
  }

  test(
    'exports and restores receipts and images cleanly across wipe',
    () async {
      final photoPath = await createSamplePhoto('photo_1.jpg', [
        10,
        20,
        30,
        40,
        50,
      ]);
      final original = Receipt(
        id: 'rec-roundtrip',
        title: 'ThinkPad X1 Carbon',
        storeName: 'Lenovo Store',
        category: ReceiptCategory.electronics,
        purchaseDate: DateTime(2025, 10, 15),
        warrantyMonths: 36,
        imagePath: photoPath,
        amount: 1999.00,
        currency: 'EUR',
        serialNumber: 'PF49X1C',
        notes: 'Business warranty',
        extractedOcrText: 'LENOVO GRAND TOTAL 1999.00 EUR',
      );
      await repository.save(original);

      final exportResult = await backupService.exportBackup(
        outputDirectory: exportDir,
      );
      expect(exportResult.receiptCount, 1);
      expect(exportResult.imageCount, 1);
      expect(File(exportResult.archivePath).existsSync(), isTrue);

      // Wipe local database and managed image.
      await repository.delete(original.id);
      await imageStorage.deleteImage(photoPath);
      expect(repository.getAll(), isEmpty);

      // Restore from verified ZIP.
      final importSummary = await backupService.importBackup(
        exportResult.archivePath,
        conflictPolicy: BackupConflictPolicy.skipExisting,
      );

      expect(importSummary.importedCount, 1);
      expect(importSummary.skippedCount, 0);
      expect(importSummary.overwrittenCount, 0);

      final restored = repository.getById('rec-roundtrip')!;
      expect(restored.title, 'ThinkPad X1 Carbon');
      expect(restored.storeName, 'Lenovo Store');
      expect(restored.category, ReceiptCategory.electronics);
      expect(restored.amount, closeTo(1999.00, 0.001));
      expect(restored.currency, 'EUR');
      expect(restored.serialNumber, 'PF49X1C');
      expect(restored.notes, 'Business warranty');
      expect(restored.extractedOcrText, contains('LENOVO'));
      expect(restored.imagePath, isNotNull);
      expect(
        await File(restored.imagePath!).readAsBytes(),
        equals([10, 20, 30, 40, 50]),
      );
    },
  );

  test(
    'rejects archive when receipts.json is tampered (SHA-256 mismatch)',
    () async {
      await repository.save(
        Receipt(
          id: 'rec-1',
          title: 'Camera',
          purchaseDate: DateTime(2025, 3, 1),
          warrantyMonths: 24,
        ),
      );
      final exportResult = await backupService.exportBackup(
        outputDirectory: exportDir,
      );
      await repository.delete('rec-1');

      // Tamper 1 byte of receipts.json without updating manifest.json checksum.
      final originalArchive = ZipDecoder().decodeBytes(
        await File(exportResult.archivePath).readAsBytes(),
      );
      final tamperedArchive = Archive();
      for (final file in originalArchive.files) {
        if (file.name == BackupArchiveService.receiptsFileName) {
          final modified = utf8.encode(
            utf8
                .decode(file.content as List<int>)
                .replaceFirst('Camera', 'Hacked'),
          );
          tamperedArchive.addFile(
            ArchiveFile(file.name, modified.length, modified),
          );
        } else {
          final bytes = file.content as List<int>;
          tamperedArchive.addFile(ArchiveFile(file.name, bytes.length, bytes));
        }
      }
      final tamperedPath = p.join(exportDir.path, 'tampered.zip');
      await File(
        tamperedPath,
      ).writeAsBytes(ZipEncoder().encode(tamperedArchive)!);

      await expectLater(
        () => backupService.importBackup(tamperedPath),
        throwsA(isA<BackupIntegrityException>()),
      );
      // Database must remain completely untouched after integrity failure.
      expect(repository.getAll(), isEmpty);
    },
  );

  test(
    'rejects archive when an embedded image fails SHA-256 verification',
    () async {
      final photoPath = await createSamplePhoto('img_check.jpg', [1, 2, 3, 4]);
      await repository.save(
        Receipt(
          id: 'rec-img',
          title: 'Headset',
          purchaseDate: DateTime(2025, 5, 5),
          warrantyMonths: 12,
          imagePath: photoPath,
        ),
      );
      final exportResult = await backupService.exportBackup(
        outputDirectory: exportDir,
      );

      final originalArchive = ZipDecoder().decodeBytes(
        await File(exportResult.archivePath).readAsBytes(),
      );
      final tamperedArchive = Archive();
      for (final file in originalArchive.files) {
        if (file.name.startsWith('images/')) {
          final corrupted = [9, 9, 9, 9];
          tamperedArchive.addFile(
            ArchiveFile(file.name, corrupted.length, corrupted),
          );
        } else {
          final bytes = file.content as List<int>;
          tamperedArchive.addFile(ArchiveFile(file.name, bytes.length, bytes));
        }
      }
      final corruptedPath = p.join(exportDir.path, 'corrupted_img.zip');
      await File(
        corruptedPath,
      ).writeAsBytes(ZipEncoder().encode(tamperedArchive)!);

      await expectLater(
        () => backupService.importBackup(corruptedPath),
        throwsA(isA<BackupIntegrityException>()),
      );
    },
  );

  test('rejects archive with unsupported future formatVersion', () async {
    final archive = Archive();
    final manifest = utf8.encode(
      jsonEncode({'formatVersion': 99, 'checksums': <String, String>{}}),
    );
    final receipts = utf8.encode('[]');
    archive.addFile(ArchiveFile('manifest.json', manifest.length, manifest));
    archive.addFile(ArchiveFile('receipts.json', receipts.length, receipts));

    final futureZip = p.join(exportDir.path, 'future.zip');
    await File(futureZip).writeAsBytes(ZipEncoder().encode(archive)!);

    await expectLater(
      () => backupService.importBackup(futureZip),
      throwsA(isA<BackupFormatException>()),
    );
  });

  test('rejects archive missing manifest.json', () async {
    final archive = Archive();
    final receipts = utf8.encode('[]');
    archive.addFile(ArchiveFile('receipts.json', receipts.length, receipts));

    final invalidZip = p.join(exportDir.path, 'no_manifest.zip');
    await File(invalidZip).writeAsBytes(ZipEncoder().encode(archive)!);

    await expectLater(
      () => backupService.importBackup(invalidZip),
      throwsA(isA<BackupFormatException>()),
    );
  });

  test('honors skipExisting vs overwriteExisting conflict policies', () async {
    await repository.save(
      Receipt(
        id: 'shared-1',
        title: 'Backup Title',
        purchaseDate: DateTime(2025, 2, 1),
        warrantyMonths: 24,
      ),
    );
    final exportResult = await backupService.exportBackup(
      outputDirectory: exportDir,
    );

    // Mutate local record after backup.
    await repository.save(
      Receipt(
        id: 'shared-1',
        title: 'Local Modified Title',
        purchaseDate: DateTime(2025, 2, 1),
        warrantyMonths: 24,
      ),
    );

    final skipSummary = await backupService.importBackup(
      exportResult.archivePath,
      conflictPolicy: BackupConflictPolicy.skipExisting,
    );
    expect(skipSummary.skippedCount, 1);
    expect(skipSummary.overwrittenCount, 0);
    expect(repository.getById('shared-1')?.title, 'Local Modified Title');

    final overwriteSummary = await backupService.importBackup(
      exportResult.archivePath,
      conflictPolicy: BackupConflictPolicy.overwriteExisting,
    );
    expect(overwriteSummary.overwrittenCount, 1);
    expect(overwriteSummary.skippedCount, 0);
    expect(repository.getById('shared-1')?.title, 'Backup Title');
  });
}
