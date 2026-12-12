import 'package:meta/meta.dart';

/// Strategy used when importing a backup that contains receipt IDs already
/// present in local storage.
enum BackupConflictPolicy { skipExisting, overwriteExisting }

/// Summary returned after creating a verified (and optionally AES-256-GCM
/// encrypted) backup archive.
@immutable
class BackupExportResult {
  const BackupExportResult({
    required this.archivePath,
    required this.receiptCount,
    required this.imageCount,
    required this.sizeBytes,
    this.encrypted = false,
  });

  final String archivePath;
  final int receiptCount;
  final int imageCount;
  final int sizeBytes;
  final bool encrypted;
}

/// Summary returned after verifying and importing a backup archive.
@immutable
class BackupImportSummary {
  const BackupImportSummary({
    required this.importedCount,
    required this.overwrittenCount,
    required this.skippedCount,
  });

  final int importedCount;
  final int overwrittenCount;
  final int skippedCount;

  int get totalProcessed => importedCount + overwrittenCount + skippedCount;
}

/// Thrown when a backup archive is missing required files or uses an
/// unsupported schema/format version.
class BackupFormatException implements Exception {
  const BackupFormatException(this.message);
  final String message;

  @override
  String toString() => 'BackupFormatException: $message';
}

/// Thrown when any archived file fails SHA-256 checksum verification against
/// `manifest.json`.
class BackupIntegrityException implements Exception {
  const BackupIntegrityException(this.message);
  final String message;

  @override
  String toString() => 'BackupIntegrityException: $message';
}

/// Thrown when attempting to import a `formatVersion: 2` encrypted archive
/// without providing a password.
class BackupPasswordRequiredException implements Exception {
  const BackupPasswordRequiredException([
    this.message = 'This backup archive is encrypted and requires a password.',
  ]);
  final String message;

  @override
  String toString() => 'BackupPasswordRequiredException: $message';
}

/// Thrown when AES-256-GCM decryption fails due to an incorrect password or
/// corrupted ciphertext/authentication tag.
class BackupDecryptionException implements Exception {
  const BackupDecryptionException([
    this.message = 'Incorrect password or corrupted encrypted backup.',
  ]);
  final String message;

  @override
  String toString() => 'BackupDecryptionException: $message';
}
