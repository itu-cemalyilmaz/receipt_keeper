import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../domain/entities/backup_models.dart';
import '../../domain/entities/receipt.dart';
import '../../domain/entities/receipt_category.dart';
import '../../domain/repositories/image_storage.dart';
import '../../domain/repositories/notification_scheduler.dart';
import '../../domain/repositories/receipt_repository.dart';
import '../local/hive_init.dart';

/// Exports and restores portable, versioned `.zip` archives containing receipt
/// JSON metadata, attached photos, and per-file **SHA-256 integrity checksums**.
class BackupArchiveService {
  BackupArchiveService({
    required ReceiptRepository repository,
    required ImageStorage imageStorage,
    required NotificationScheduler notificationScheduler,
    Future<Directory> Function()? tempDirectoryProvider,
  }) : _repository = repository,
       _imageStorage = imageStorage,
       _notificationScheduler = notificationScheduler,
       _tempDirectoryProvider = tempDirectoryProvider ?? getTemporaryDirectory;

  static const int currentFormatVersion = 1;
  static const String manifestFileName = 'manifest.json';
  static const String receiptsFileName = 'receipts.json';

  final ReceiptRepository _repository;
  final ImageStorage _imageStorage;
  final NotificationScheduler _notificationScheduler;
  final Future<Directory> Function()? _tempDirectoryProvider;

  /// Creates an atomic, SHA-256 verified `.zip` archive in [outputDirectory]
  /// (defaults to the OS temporary directory).
  Future<BackupExportResult> exportBackup({Directory? outputDirectory}) async {
    final targetDir =
        outputDirectory ??
        await (_tempDirectoryProvider ?? getTemporaryDirectory)();
    if (!await targetDir.exists()) {
      await targetDir.create(recursive: true);
    }

    final receipts = _repository.getAll();
    final archive = Archive();
    final checksums = <String, String>{};
    final serializedReceipts = <Map<String, dynamic>>[];
    var imageCount = 0;

    for (final receipt in receipts) {
      String? archiveImagePath;
      if (receipt.imagePath != null && receipt.imagePath!.isNotEmpty) {
        final imageFile = File(receipt.imagePath!);
        if (await imageFile.exists()) {
          final bytes = await imageFile.readAsBytes();
          final ext = p.extension(imageFile.path).toLowerCase();
          final safeExt = ext.isEmpty ? '.jpg' : ext;
          archiveImagePath = 'images/${receipt.id}$safeExt';
          archive.addFile(ArchiveFile(archiveImagePath, bytes.length, bytes));
          checksums[archiveImagePath] = sha256.convert(bytes).toString();
          imageCount++;
        }
      }

      serializedReceipts.add(_receiptToJson(receipt, archiveImagePath));
    }

    final receiptsPayload = utf8.encode(
      const JsonEncoder.withIndent('  ').convert(serializedReceipts),
    );
    archive.addFile(
      ArchiveFile(receiptsFileName, receiptsPayload.length, receiptsPayload),
    );
    checksums[receiptsFileName] = sha256.convert(receiptsPayload).toString();

    final manifest = <String, dynamic>{
      'formatVersion': currentFormatVersion,
      'schemaVersion': currentSchemaVersion,
      'exportedAt': DateTime.now().toUtc().toIso8601String(),
      'receiptCount': receipts.length,
      'imageCount': imageCount,
      'checksumAlgorithm': 'SHA-256',
      'checksums': checksums,
    };
    final manifestBytes = utf8.encode(
      const JsonEncoder.withIndent('  ').convert(manifest),
    );
    archive.addFile(
      ArchiveFile(manifestFileName, manifestBytes.length, manifestBytes),
    );

    final encodedZip = ZipEncoder().encode(archive);
    if (encodedZip == null) {
      throw const BackupFormatException('Failed to encode ZIP backup archive.');
    }

    final timestamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
    final finalPath = p.join(
      targetDir.path,
      'receipt_keeper_backup_$timestamp.zip',
    );
    final tempPath = '$finalPath.tmp';
    final tempFile = File(tempPath);
    await tempFile.writeAsBytes(encodedZip, flush: true);
    final finalFile = await tempFile.rename(finalPath);

    return BackupExportResult(
      archivePath: finalFile.path,
      receiptCount: receipts.length,
      imageCount: imageCount,
      sizeBytes: encodedZip.length,
    );
  }

  /// Verifies SHA-256 checksums for all files inside [zipPath] BEFORE mutating
  /// local storage, then restores receipts according to [conflictPolicy].
  Future<BackupImportSummary> importBackup(
    String zipPath, {
    BackupConflictPolicy conflictPolicy = BackupConflictPolicy.skipExisting,
    List<int> reminderLeadDays = const [30, 7, 1],
  }) async {
    final zipFile = File(zipPath);
    if (!await zipFile.exists()) {
      throw BackupFormatException('Backup file not found: $zipPath');
    }

    final rawBytes = await zipFile.readAsBytes();
    final Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(rawBytes, verify: true);
    } catch (error) {
      throw BackupFormatException('Invalid or corrupted ZIP file: $error');
    }

    final entries = <String, ArchiveFile>{
      for (final file in archive.files)
        if (file.isFile) file.name: file,
    };

    final manifestEntry = entries[manifestFileName];
    final receiptsEntry = entries[receiptsFileName];
    if (manifestEntry == null || receiptsEntry == null) {
      throw const BackupFormatException(
        'Backup archive is missing manifest.json or receipts.json.',
      );
    }

    final Map<String, dynamic> manifest;
    try {
      manifest =
          jsonDecode(utf8.decode(manifestEntry.content as List<int>))
              as Map<String, dynamic>;
    } catch (error) {
      throw BackupFormatException('Malformed manifest.json: $error');
    }

    final formatVersion = (manifest['formatVersion'] as num?)?.toInt();
    if (formatVersion == null || formatVersion > currentFormatVersion) {
      throw BackupFormatException(
        'Unsupported backup format version: $formatVersion',
      );
    }

    final checksumsRaw = manifest['checksums'];
    if (checksumsRaw is! Map) {
      throw const BackupFormatException(
        'manifest.json is missing SHA-256 checksums table.',
      );
    }

    // Step 1: Verify cryptographic integrity of EVERY listed entry BEFORE writes.
    final checksums = checksumsRaw.map(
      (key, value) => MapEntry(key.toString(), value.toString()),
    );
    if (!checksums.containsKey(receiptsFileName)) {
      throw const BackupIntegrityException(
        'Checksum entry for receipts.json is missing.',
      );
    }
    for (final entry in checksums.entries) {
      final archivedFile = entries[entry.key];
      if (archivedFile == null) {
        throw BackupIntegrityException(
          'Referenced file "${entry.key}" is missing from archive.',
        );
      }
      final bytes = archivedFile.content as List<int>;
      final actualHash = sha256.convert(bytes).toString();
      if (actualHash != entry.value) {
        throw BackupIntegrityException(
          'SHA-256 checksum mismatch for "${entry.key}". Archive may be corrupted or tampered.',
        );
      }
    }

    // Step 2: Parse validated receipts payload.
    final List<dynamic> decodedReceipts;
    try {
      decodedReceipts =
          jsonDecode(utf8.decode(receiptsEntry.content as List<int>))
              as List<dynamic>;
    } catch (error) {
      throw BackupFormatException('Malformed receipts.json: $error');
    }

    // Step 3: Apply conflict policy and persist verified records + images.
    final stagingDir = await Directory.systemTemp.createTemp(
      'receipt_keeper_restore_',
    );
    var importedCount = 0;
    var overwrittenCount = 0;
    var skippedCount = 0;

    try {
      for (final raw in decodedReceipts) {
        final json = raw as Map<String, dynamic>;
        final id = json['id'] as String;
        final existing = _repository.getById(id);

        if (existing != null &&
            conflictPolicy == BackupConflictPolicy.skipExisting) {
          skippedCount++;
          continue;
        }

        String? restoredImagePath;
        final archiveImagePath = json['archiveImagePath'] as String?;
        if (archiveImagePath != null && entries.containsKey(archiveImagePath)) {
          final imageBytes = entries[archiveImagePath]!.content as List<int>;
          final ext = p.extension(archiveImagePath);
          final stagedFile = File(p.join(stagingDir.path, '$id$ext'));
          await stagedFile.writeAsBytes(imageBytes, flush: true);
          restoredImagePath = await _imageStorage.persistImage(
            sourcePath: stagedFile.path,
            receiptId: id,
          );
        }

        final receipt = _receiptFromJson(json, restoredImagePath);
        await _repository.save(receipt);

        if (existing != null &&
            existing.imagePath != null &&
            existing.imagePath != restoredImagePath) {
          await _imageStorage.deleteImage(existing.imagePath);
        }

        try {
          await _notificationScheduler.scheduleExpiryReminders(
            receipt,
            leadDays: reminderLeadDays,
          );
        } catch (_) {
          // Do not block restore if local notifications are unsupported.
        }

        if (existing != null) {
          overwrittenCount++;
        } else {
          importedCount++;
        }
      }
    } finally {
      if (await stagingDir.exists()) {
        await stagingDir.delete(recursive: true);
      }
    }

    return BackupImportSummary(
      importedCount: importedCount,
      overwrittenCount: overwrittenCount,
      skippedCount: skippedCount,
    );
  }

  Map<String, dynamic> _receiptToJson(
    Receipt receipt,
    String? archiveImagePath,
  ) => {
    'id': receipt.id,
    'title': receipt.title,
    'purchaseDate': receipt.purchaseDate.toIso8601String(),
    'warrantyMonths': receipt.warrantyMonths,
    'archiveImagePath': archiveImagePath,
    'notes': receipt.notes,
    'storeName': receipt.storeName,
    'category': receipt.category.storageKey,
    'amount': receipt.amount,
    'currency': receipt.currency,
    'serialNumber': receipt.serialNumber,
    'extractedOcrText': receipt.extractedOcrText,
    'createdAt': receipt.createdAt.toIso8601String(),
    'updatedAt': receipt.updatedAt.toIso8601String(),
  };

  Receipt _receiptFromJson(
    Map<String, dynamic> json,
    String? restoredImagePath,
  ) => Receipt(
    id: json['id'] as String,
    title: json['title'] as String,
    purchaseDate: DateTime.parse(json['purchaseDate'] as String),
    warrantyMonths: (json['warrantyMonths'] as num).toInt(),
    imagePath: restoredImagePath,
    notes: json['notes'] as String?,
    storeName: json['storeName'] as String?,
    category: ReceiptCategory.fromStorageKey(json['category'] as String?),
    amount: (json['amount'] as num?)?.toDouble(),
    currency: (json['currency'] as String?) ?? 'TRY',
    serialNumber: json['serialNumber'] as String?,
    extractedOcrText: json['extractedOcrText'] as String?,
    createdAt: json['createdAt'] != null
        ? DateTime.parse(json['createdAt'] as String)
        : null,
    updatedAt: json['updatedAt'] != null
        ? DateTime.parse(json['updatedAt'] as String)
        : null,
  );
}
