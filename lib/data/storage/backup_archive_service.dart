import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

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
///
/// CPU-intensive ZIP compression, decompression, and SHA-256 hashing are
/// offloaded to a background Dart `Isolate` so UI animations never stutter.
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
    final exportItems = [
      for (final receipt in receipts)
        _ExportReceiptInput(
          jsonWithoutImage: _receiptToJson(receipt, null),
          id: receipt.id,
          localImagePath: receipt.imagePath,
        ),
    ];

    final timestamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
    final finalPath = p.join(
      targetDir.path,
      'receipt_keeper_backup_$timestamp.zip',
    );

    // Offload image reading, SHA-256 hashing, ZIP encoding, and atomic write.
    return Isolate.run(
      () => _encodeBackupArchive(
        items: exportItems,
        finalPath: finalPath,
        formatVersion: currentFormatVersion,
        schemaVersion: currentSchemaVersion,
      ),
    );
  }

  /// Verifies SHA-256 checksums for all files inside [zipPath] on a background
  /// isolate BEFORE mutating local storage, then restores receipts according
  /// to [conflictPolicy].
  Future<BackupImportSummary> importBackup(
    String zipPath, {
    BackupConflictPolicy conflictPolicy = BackupConflictPolicy.skipExisting,
    List<int> reminderLeadDays = const [30, 7, 1],
  }) async {
    final decoded = await Isolate.run(
      () => _decodeAndVerifyBackupArchive(
        zipPath: zipPath,
        maxFormatVersion: currentFormatVersion,
      ),
    );

    final stagingDir = await Directory.systemTemp.createTemp(
      'receipt_keeper_restore_',
    );
    var importedCount = 0;
    var overwrittenCount = 0;
    var skippedCount = 0;

    try {
      for (final json in decoded.receipts) {
        final id = json['id'] as String;
        final existing = _repository.getById(id);

        if (existing != null &&
            conflictPolicy == BackupConflictPolicy.skipExisting) {
          skippedCount++;
          continue;
        }

        String? restoredImagePath;
        final archiveImagePath = json['archiveImagePath'] as String?;
        final imageBytes = archiveImagePath != null
            ? decoded.images[archiveImagePath]
            : null;
        if (archiveImagePath != null && imageBytes != null) {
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

  static Map<String, dynamic> _receiptToJson(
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

  static Receipt _receiptFromJson(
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

class _ExportReceiptInput {
  const _ExportReceiptInput({
    required this.jsonWithoutImage,
    required this.id,
    required this.localImagePath,
  });

  final Map<String, dynamic> jsonWithoutImage;
  final String id;
  final String? localImagePath;
}

class _DecodedBackup {
  const _DecodedBackup({required this.receipts, required this.images});

  final List<Map<String, dynamic>> receipts;
  final Map<String, List<int>> images;
}

BackupExportResult _encodeBackupArchive({
  required List<_ExportReceiptInput> items,
  required String finalPath,
  required int formatVersion,
  required int schemaVersion,
}) {
  final archive = Archive();
  final checksums = <String, String>{};
  final serializedReceipts = <Map<String, dynamic>>[];
  var imageCount = 0;

  for (final item in items) {
    String? archiveImagePath;
    final localPath = item.localImagePath;
    if (localPath != null && localPath.isNotEmpty) {
      final imageFile = File(localPath);
      if (imageFile.existsSync()) {
        final bytes = imageFile.readAsBytesSync();
        final ext = p.extension(imageFile.path).toLowerCase();
        final safeExt = ext.isEmpty ? '.jpg' : ext;
        archiveImagePath = 'images/${item.id}$safeExt';
        archive.addFile(ArchiveFile(archiveImagePath, bytes.length, bytes));
        checksums[archiveImagePath] = sha256.convert(bytes).toString();
        imageCount++;
      }
    }

    final map = Map<String, dynamic>.of(item.jsonWithoutImage)
      ..['archiveImagePath'] = archiveImagePath;
    serializedReceipts.add(map);
  }

  final receiptsPayload = utf8.encode(
    const JsonEncoder.withIndent('  ').convert(serializedReceipts),
  );
  archive.addFile(
    ArchiveFile(
      BackupArchiveService.receiptsFileName,
      receiptsPayload.length,
      receiptsPayload,
    ),
  );
  checksums[BackupArchiveService.receiptsFileName] = sha256
      .convert(receiptsPayload)
      .toString();

  final manifest = <String, dynamic>{
    'formatVersion': formatVersion,
    'schemaVersion': schemaVersion,
    'exportedAt': DateTime.now().toUtc().toIso8601String(),
    'receiptCount': items.length,
    'imageCount': imageCount,
    'checksumAlgorithm': 'SHA-256',
    'checksums': checksums,
  };
  final manifestBytes = utf8.encode(
    const JsonEncoder.withIndent('  ').convert(manifest),
  );
  archive.addFile(
    ArchiveFile(
      BackupArchiveService.manifestFileName,
      manifestBytes.length,
      manifestBytes,
    ),
  );

  final encodedZip = ZipEncoder().encode(archive);
  if (encodedZip == null) {
    throw const BackupFormatException('Failed to encode ZIP backup archive.');
  }

  final tempFile = File('$finalPath.tmp');
  tempFile.writeAsBytesSync(encodedZip, flush: true);
  final finalFile = tempFile.renameSync(finalPath);

  return BackupExportResult(
    archivePath: finalFile.path,
    receiptCount: items.length,
    imageCount: imageCount,
    sizeBytes: encodedZip.length,
  );
}

_DecodedBackup _decodeAndVerifyBackupArchive({
  required String zipPath,
  required int maxFormatVersion,
}) {
  final zipFile = File(zipPath);
  if (!zipFile.existsSync()) {
    throw BackupFormatException('Backup file not found: $zipPath');
  }

  final rawBytes = zipFile.readAsBytesSync();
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

  final manifestEntry = entries[BackupArchiveService.manifestFileName];
  final receiptsEntry = entries[BackupArchiveService.receiptsFileName];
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
  if (formatVersion == null || formatVersion > maxFormatVersion) {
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

  final checksums = checksumsRaw.map(
    (key, value) => MapEntry(key.toString(), value.toString()),
  );
  if (!checksums.containsKey(BackupArchiveService.receiptsFileName)) {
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

  final List<dynamic> decodedReceipts;
  try {
    decodedReceipts =
        jsonDecode(utf8.decode(receiptsEntry.content as List<int>))
            as List<dynamic>;
  } catch (error) {
    throw BackupFormatException('Malformed receipts.json: $error');
  }

  final images = <String, List<int>>{};
  for (final entry in entries.entries) {
    if (entry.key.startsWith('images/')) {
      images[entry.key] = List<int>.from(entry.value.content as List<int>);
    }
  }

  return _DecodedBackup(
    receipts: decodedReceipts.cast<Map<String, dynamic>>(),
    images: images,
  );
}
