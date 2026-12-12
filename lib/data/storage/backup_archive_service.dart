import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:cryptography/cryptography.dart' as crypto_lib;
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
/// JSON metadata, primary photos, extra attachments (photos / e-Archive PDFs),
/// per-file **SHA-256 integrity checksums**, and optional **AES-256-GCM**
/// password encryption (`formatVersion: 2`, PBKDF2-HMAC-SHA256).
///
/// All compression, PBKDF2 key derivation, AES-GCM encryption/decryption, and
/// SHA-256 verification execute inside a background Dart `Isolate`.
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

  static const int unencryptedFormatVersion = 1;
  static const int encryptedFormatVersion = 2;
  static const int maxSupportedFormatVersion = encryptedFormatVersion;
  static const int pbkdf2Iterations = 100000;
  static const String manifestFileName = 'manifest.json';
  static const String receiptsFileName = 'receipts.json';
  static const String encryptedPayloadFileName = 'payload.enc';

  final ReceiptRepository _repository;
  final ImageStorage _imageStorage;
  final NotificationScheduler _notificationScheduler;
  final Future<Directory> Function()? _tempDirectoryProvider;

  /// Quickly inspects outer `manifest.json` to determine whether [zipPath] is
  /// an AES-256-GCM password-encrypted (`formatVersion: 2`) backup.
  Future<bool> isEncryptedBackup(String zipPath) {
    return Isolate.run(() => _inspectIsEncrypted(zipPath));
  }

  /// Creates an atomic, SHA-256 verified `.zip` archive in [outputDirectory].
  ///
  /// When [password] is non-empty, wraps the verified archive inside an
  /// authenticated AES-256-GCM encrypted envelope (`formatVersion: 2`).
  Future<BackupExportResult> exportBackup({
    Directory? outputDirectory,
    String? password,
  }) async {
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
          jsonWithoutMedia: _receiptToJson(receipt, null, const []),
          id: receipt.id,
          localImagePath: receipt.imagePath,
          localAttachmentPaths: receipt.attachmentPaths,
        ),
    ];

    final isEncrypted = password != null && password.isNotEmpty;
    final timestamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
    final suffix = isEncrypted ? '_encrypted' : '';
    final finalPath = p.join(
      targetDir.path,
      'receipt_keeper_backup_$timestamp$suffix.zip',
    );

    return Isolate.run(
      () => _encodeBackupArchive(
        items: exportItems,
        finalPath: finalPath,
        schemaVersion: currentSchemaVersion,
        password: isEncrypted ? password : null,
      ),
    );
  }

  /// Verifies SHA-256 checksums (and decrypts AES-256-GCM when encrypted) on a
  /// background isolate BEFORE mutating local storage, then restores receipts
  /// according to [conflictPolicy].
  Future<BackupImportSummary> importBackup(
    String zipPath, {
    String? password,
    BackupConflictPolicy conflictPolicy = BackupConflictPolicy.skipExisting,
    List<int> reminderLeadDays = const [30, 7, 1],
  }) async {
    final decoded = await Isolate.run(
      () => _decodeAndVerifyBackupArchive(
        zipPath: zipPath,
        password: password,
        maxFormatVersion: maxSupportedFormatVersion,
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
            ? decoded.files[archiveImagePath]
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

        final restoredAttachments = <String>[];
        final rawAttList = json['archiveAttachmentPaths'];
        if (rawAttList is List) {
          for (var i = 0; i < rawAttList.length; i++) {
            final archivePath = rawAttList[i]?.toString();
            if (archivePath == null) continue;
            final bytes = decoded.files[archivePath];
            if (bytes == null) continue;
            final ext = p.extension(archivePath);
            final stagedAtt = File(p.join(stagingDir.path, '${id}_att$i$ext'));
            await stagedAtt.writeAsBytes(bytes, flush: true);
            final persisted = await _imageStorage.persistImage(
              sourcePath: stagedAtt.path,
              receiptId: '${id}_att$i',
            );
            restoredAttachments.add(persisted);
          }
        }

        final receipt = _receiptFromJson(
          json,
          restoredImagePath,
          restoredAttachments,
        );
        await _repository.save(receipt);

        if (existing != null) {
          for (final oldPath in existing.allMediaPaths) {
            if (!receipt.allMediaPaths.contains(oldPath)) {
              await _imageStorage.deleteImage(oldPath);
            }
          }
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
    List<String> archiveAttachmentPaths,
  ) => {
    'id': receipt.id,
    'title': receipt.title,
    'purchaseDate': receipt.purchaseDate.toIso8601String(),
    'warrantyMonths': receipt.warrantyMonths,
    'archiveImagePath': archiveImagePath,
    'archiveAttachmentPaths': archiveAttachmentPaths,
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
    List<String> restoredAttachments,
  ) => Receipt(
    id: json['id'] as String,
    title: json['title'] as String,
    purchaseDate: DateTime.parse(json['purchaseDate'] as String),
    warrantyMonths: (json['warrantyMonths'] as num).toInt(),
    imagePath: restoredImagePath,
    attachmentPaths: restoredAttachments,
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
    required this.jsonWithoutMedia,
    required this.id,
    required this.localImagePath,
    required this.localAttachmentPaths,
  });

  final Map<String, dynamic> jsonWithoutMedia;
  final String id;
  final String? localImagePath;
  final List<String> localAttachmentPaths;
}

class _DecodedBackup {
  const _DecodedBackup({required this.receipts, required this.files});

  final List<Map<String, dynamic>> receipts;
  final Map<String, List<int>> files;
}

bool _inspectIsEncrypted(String zipPath) {
  final file = File(zipPath);
  if (!file.existsSync()) return false;
  try {
    final archive = ZipDecoder().decodeBytes(file.readAsBytesSync());
    for (final entry in archive.files) {
      if (entry.isFile && entry.name == BackupArchiveService.manifestFileName) {
        final manifest =
            jsonDecode(utf8.decode(entry.content as List<int>))
                as Map<String, dynamic>;
        return manifest['encrypted'] == true;
      }
    }
  } catch (_) {
    return false;
  }
  return false;
}

Future<BackupExportResult> _encodeBackupArchive({
  required List<_ExportReceiptInput> items,
  required String finalPath,
  required int schemaVersion,
  required String? password,
}) async {
  final innerArchive = Archive();
  final checksums = <String, String>{};
  final serializedReceipts = <Map<String, dynamic>>[];
  var mediaCount = 0;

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
        innerArchive.addFile(
          ArchiveFile(archiveImagePath, bytes.length, bytes),
        );
        checksums[archiveImagePath] = sha256.convert(bytes).toString();
        mediaCount++;
      }
    }

    final archiveAttachmentPaths = <String>[];
    for (var i = 0; i < item.localAttachmentPaths.length; i++) {
      final attFile = File(item.localAttachmentPaths[i]);
      if (!attFile.existsSync()) continue;
      final bytes = attFile.readAsBytesSync();
      final ext = p.extension(attFile.path).toLowerCase();
      final safeExt = ext.isEmpty ? '.bin' : ext;
      final archiveAttPath = 'attachments/${item.id}_$i$safeExt';
      innerArchive.addFile(ArchiveFile(archiveAttPath, bytes.length, bytes));
      checksums[archiveAttPath] = sha256.convert(bytes).toString();
      archiveAttachmentPaths.add(archiveAttPath);
      mediaCount++;
    }

    final map = Map<String, dynamic>.of(item.jsonWithoutMedia)
      ..['archiveImagePath'] = archiveImagePath
      ..['archiveAttachmentPaths'] = archiveAttachmentPaths;
    serializedReceipts.add(map);
  }

  final receiptsPayload = utf8.encode(
    const JsonEncoder.withIndent('  ').convert(serializedReceipts),
  );
  innerArchive.addFile(
    ArchiveFile(
      BackupArchiveService.receiptsFileName,
      receiptsPayload.length,
      receiptsPayload,
    ),
  );
  checksums[BackupArchiveService.receiptsFileName] = sha256
      .convert(receiptsPayload)
      .toString();

  final innerManifest = <String, dynamic>{
    'formatVersion': BackupArchiveService.unencryptedFormatVersion,
    'schemaVersion': schemaVersion,
    'exportedAt': DateTime.now().toUtc().toIso8601String(),
    'receiptCount': items.length,
    'imageCount': mediaCount,
    'checksumAlgorithm': 'SHA-256',
    'checksums': checksums,
  };
  final innerManifestBytes = utf8.encode(
    const JsonEncoder.withIndent('  ').convert(innerManifest),
  );
  innerArchive.addFile(
    ArchiveFile(
      BackupArchiveService.manifestFileName,
      innerManifestBytes.length,
      innerManifestBytes,
    ),
  );

  final innerZipBytes = ZipEncoder().encode(innerArchive);
  late final List<int> finalZipBytes;
  final isEncrypted = password != null && password.isNotEmpty;

  if (!isEncrypted) {
    finalZipBytes = innerZipBytes;
  } else {
    final secureRandom = Random.secure();
    final salt = List<int>.generate(16, (_) => secureRandom.nextInt(256));
    final nonce = List<int>.generate(12, (_) => secureRandom.nextInt(256));

    final pbkdf2 = crypto_lib.Pbkdf2(
      macAlgorithm: crypto_lib.Hmac.sha256(),
      iterations: BackupArchiveService.pbkdf2Iterations,
      bits: 256,
    );
    final secretKey = await pbkdf2.deriveKeyFromPassword(
      password: password,
      nonce: salt,
    );

    final aesGcm = crypto_lib.AesGcm.with256bits();
    final secretBox = await aesGcm.encrypt(
      innerZipBytes,
      secretKey: secretKey,
      nonce: nonce,
    );

    final cipherBytes = secretBox.cipherText;
    final outerManifest = <String, dynamic>{
      'formatVersion': BackupArchiveService.encryptedFormatVersion,
      'schemaVersion': schemaVersion,
      'encrypted': true,
      'kdf': 'PBKDF2-HMAC-SHA256',
      'kdfIterations': BackupArchiveService.pbkdf2Iterations,
      'cipher': 'AES-256-GCM',
      'salt': base64Encode(salt),
      'nonce': base64Encode(nonce),
      'mac': base64Encode(secretBox.mac.bytes),
      'payloadSha256': sha256.convert(cipherBytes).toString(),
      'exportedAt': DateTime.now().toUtc().toIso8601String(),
      'receiptCount': items.length,
      'imageCount': mediaCount,
    };
    final outerManifestBytes = utf8.encode(
      const JsonEncoder.withIndent('  ').convert(outerManifest),
    );

    final outerArchive = Archive()
      ..addFile(
        ArchiveFile(
          BackupArchiveService.manifestFileName,
          outerManifestBytes.length,
          outerManifestBytes,
        ),
      )
      ..addFile(
        ArchiveFile(
          BackupArchiveService.encryptedPayloadFileName,
          cipherBytes.length,
          cipherBytes,
        ),
      );
    finalZipBytes = ZipEncoder().encode(outerArchive);
  }

  final tempFile = File('$finalPath.tmp');
  tempFile.writeAsBytesSync(finalZipBytes, flush: true);
  final finalFile = tempFile.renameSync(finalPath);

  return BackupExportResult(
    archivePath: finalFile.path,
    receiptCount: items.length,
    imageCount: mediaCount,
    sizeBytes: finalZipBytes.length,
    encrypted: isEncrypted,
  );
}

Future<_DecodedBackup> _decodeAndVerifyBackupArchive({
  required String zipPath,
  required String? password,
  required int maxFormatVersion,
}) async {
  final zipFile = File(zipPath);
  if (!zipFile.existsSync()) {
    throw BackupFormatException('Backup file not found: $zipPath');
  }

  final rawBytes = zipFile.readAsBytesSync();
  final Archive outerArchive;
  try {
    outerArchive = ZipDecoder().decodeBytes(rawBytes, verify: true);
  } catch (error) {
    throw BackupFormatException('Invalid or corrupted ZIP file: $error');
  }

  final outerEntries = <String, ArchiveFile>{
    for (final file in outerArchive.files)
      if (file.isFile) file.name: file,
  };

  final outerManifestEntry =
      outerEntries[BackupArchiveService.manifestFileName];
  if (outerManifestEntry == null) {
    throw const BackupFormatException(
      'Backup archive is missing manifest.json.',
    );
  }

  final Map<String, dynamic> outerManifest;
  try {
    outerManifest =
        jsonDecode(utf8.decode(outerManifestEntry.content as List<int>))
            as Map<String, dynamic>;
  } catch (error) {
    throw BackupFormatException('Malformed manifest.json: $error');
  }

  final formatVersion = (outerManifest['formatVersion'] as num?)?.toInt();
  if (formatVersion == null || formatVersion > maxFormatVersion) {
    throw BackupFormatException(
      'Unsupported backup format version: $formatVersion',
    );
  }

  // Handle formatVersion 2 (AES-256-GCM encrypted envelope).
  if (outerManifest['encrypted'] == true) {
    if (password == null || password.isEmpty) {
      throw const BackupPasswordRequiredException();
    }

    final payloadEntry =
        outerEntries[BackupArchiveService.encryptedPayloadFileName];
    if (payloadEntry == null) {
      throw const BackupFormatException(
        'Encrypted archive is missing payload.enc.',
      );
    }

    final cipherBytes = payloadEntry.content as List<int>;
    final expectedPayloadHash = outerManifest['payloadSha256'] as String?;
    if (expectedPayloadHash == null ||
        sha256.convert(cipherBytes).toString() != expectedPayloadHash) {
      throw const BackupIntegrityException(
        'Encrypted payload failed SHA-256 verification.',
      );
    }

    final salt = base64Decode(outerManifest['salt'] as String);
    final nonce = base64Decode(outerManifest['nonce'] as String);
    final macBytes = base64Decode(outerManifest['mac'] as String);
    final iterations =
        (outerManifest['kdfIterations'] as num?)?.toInt() ??
        BackupArchiveService.pbkdf2Iterations;

    final pbkdf2 = crypto_lib.Pbkdf2(
      macAlgorithm: crypto_lib.Hmac.sha256(),
      iterations: iterations,
      bits: 256,
    );
    final secretKey = await pbkdf2.deriveKeyFromPassword(
      password: password,
      nonce: salt,
    );

    final aesGcm = crypto_lib.AesGcm.with256bits();
    final List<int> decryptedInnerZip;
    try {
      decryptedInnerZip = await aesGcm.decrypt(
        crypto_lib.SecretBox(
          cipherBytes,
          nonce: nonce,
          mac: crypto_lib.Mac(macBytes),
        ),
        secretKey: secretKey,
      );
    } on crypto_lib.SecretBoxAuthenticationError {
      throw const BackupDecryptionException();
    } catch (_) {
      throw const BackupDecryptionException();
    }

    final Archive innerArchive;
    try {
      innerArchive = ZipDecoder().decodeBytes(decryptedInnerZip, verify: true);
    } catch (error) {
      throw BackupFormatException('Corrupted decrypted backup archive: $error');
    }

    return _verifyAndExtractInnerArchive(innerArchive);
  }

  return _verifyAndExtractInnerArchive(outerArchive);
}

_DecodedBackup _verifyAndExtractInnerArchive(Archive archive) {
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

  final files = <String, List<int>>{};
  for (final entry in entries.entries) {
    if (entry.key.startsWith('images/') ||
        entry.key.startsWith('attachments/')) {
      files[entry.key] = List<int>.from(entry.value.content as List<int>);
    }
  }

  return _DecodedBackup(
    receipts: decodedReceipts.cast<Map<String, dynamic>>(),
    files: files,
  );
}
