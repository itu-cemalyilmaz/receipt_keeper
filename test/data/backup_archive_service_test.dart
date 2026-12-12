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

  Future<String> createSampleAsset(String name, List<int> bytes) async {
    final src = File(p.join(tempRoot.path, name));
    await src.writeAsBytes(bytes, flush: true);
    return imageStorage.persistImage(sourcePath: src.path, receiptId: name);
  }

  test(
    'exports and restores receipts, photos, and PDF attachments cleanly',
    () async {
      final photoPath = await createSampleAsset('photo_1.jpg', [
        10,
        20,
        30,
        40,
      ]);
      final pdfPath = await createSampleAsset(
        'invoice_1.pdf',
        utf8.encode('%PDF-1.4 sample'),
      );
      final original = Receipt(
        id: 'rec-roundtrip',
        title: 'ThinkPad X1 Carbon',
        storeName: 'Lenovo Store',
        category: ReceiptCategory.electronics,
        purchaseDate: DateTime(2025, 10, 15),
        warrantyMonths: 36,
        imagePath: photoPath,
        attachmentPaths: [pdfPath],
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
      expect(exportResult.imageCount, 2);
      expect(exportResult.encrypted, isFalse);
      expect(
        await backupService.isEncryptedBackup(exportResult.archivePath),
        isFalse,
      );

      // Wipe local database and managed files.
      await repository.delete(original.id);
      await imageStorage.deleteImage(photoPath);
      await imageStorage.deleteImage(pdfPath);
      expect(repository.getAll(), isEmpty);

      final importSummary = await backupService.importBackup(
        exportResult.archivePath,
        conflictPolicy: BackupConflictPolicy.skipExisting,
      );

      expect(importSummary.importedCount, 1);
      final restored = repository.getById('rec-roundtrip')!;
      expect(restored.title, 'ThinkPad X1 Carbon');
      expect(restored.attachmentPaths.length, 1);
      expect(
        await File(restored.attachmentPaths.first).readAsBytes(),
        equals(utf8.encode('%PDF-1.4 sample')),
      );
      expect(
        await File(restored.imagePath!).readAsBytes(),
        equals([10, 20, 30, 40]),
      );
    },
  );

  test(
    'exports and restores AES-256-GCM encrypted backup (formatVersion 2)',
    () async {
      final photoPath = await createSampleAsset('enc_photo.jpg', [7, 8, 9]);
      final pdfPath = await createSampleAsset(
        'enc_doc.pdf',
        utf8.encode('%PDF-1.7'),
      );
      await repository.save(
        Receipt(
          id: 'rec-enc',
          title: 'MacBook Air M4',
          purchaseDate: DateTime(2026, 2, 1),
          warrantyMonths: 24,
          imagePath: photoPath,
          attachmentPaths: [pdfPath],
        ),
      );

      final exportResult = await backupService.exportBackup(
        outputDirectory: exportDir,
        password: 'strong-passphrase-2026',
      );
      expect(exportResult.encrypted, isTrue);
      expect(
        await backupService.isEncryptedBackup(exportResult.archivePath),
        isTrue,
      );

      await repository.delete('rec-enc');
      await imageStorage.deleteImage(photoPath);
      await imageStorage.deleteImage(pdfPath);

      // Missing password must fail cleanly.
      await expectLater(
        () => backupService.importBackup(exportResult.archivePath),
        throwsA(isA<BackupPasswordRequiredException>()),
      );

      // Wrong password must fail AES-GCM authentication.
      await expectLater(
        () => backupService.importBackup(
          exportResult.archivePath,
          password: 'wrong-password',
        ),
        throwsA(isA<BackupDecryptionException>()),
      );
      expect(repository.getAll(), isEmpty);

      // Correct password decrypts, verifies inner SHA-256, and restores everything.
      final summary = await backupService.importBackup(
        exportResult.archivePath,
        password: 'strong-passphrase-2026',
      );
      expect(summary.importedCount, 1);
      final restored = repository.getById('rec-enc')!;
      expect(restored.title, 'MacBook Air M4');
      expect(restored.attachmentPaths.length, 1);
      expect(await File(restored.imagePath!).readAsBytes(), equals([7, 8, 9]));
    },
  );

  test('rejects tampered encrypted payload.enc before decryption', () async {
    await repository.save(
      Receipt(
        id: 'rec-enc-tamper',
        title: 'Secret Receipt',
        purchaseDate: DateTime(2025, 4, 1),
        warrantyMonths: 12,
      ),
    );
    final exportResult = await backupService.exportBackup(
      outputDirectory: exportDir,
      password: 'my-password',
    );

    final originalArchive = ZipDecoder().decodeBytes(
      await File(exportResult.archivePath).readAsBytes(),
    );
    final tamperedArchive = Archive();
    for (final file in originalArchive.files) {
      if (file.name == BackupArchiveService.encryptedPayloadFileName) {
        final bytes = List<int>.from(file.content as List<int>);
        bytes[0] = bytes[0] ^ 0xFF;
        tamperedArchive.addFile(ArchiveFile(file.name, bytes.length, bytes));
      } else {
        final bytes = file.content as List<int>;
        tamperedArchive.addFile(ArchiveFile(file.name, bytes.length, bytes));
      }
    }
    final tamperedPath = p.join(exportDir.path, 'tampered_enc.zip');
    await File(tamperedPath).writeAsBytes(ZipEncoder().encode(tamperedArchive));

    await expectLater(
      () => backupService.importBackup(tamperedPath, password: 'my-password'),
      throwsA(isA<BackupIntegrityException>()),
    );
  });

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
      ).writeAsBytes(ZipEncoder().encode(tamperedArchive));

      await expectLater(
        () => backupService.importBackup(tamperedPath),
        throwsA(isA<BackupIntegrityException>()),
      );
      expect(repository.getAll(), isEmpty);
    },
  );

  test(
    'rejects archive when an embedded image fails SHA-256 verification',
    () async {
      final photoPath = await createSampleAsset('img_check.jpg', [1, 2, 3, 4]);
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
      ).writeAsBytes(ZipEncoder().encode(tamperedArchive));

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
    await File(futureZip).writeAsBytes(ZipEncoder().encode(archive));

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
    await File(invalidZip).writeAsBytes(ZipEncoder().encode(archive));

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
