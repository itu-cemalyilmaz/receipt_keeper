import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../domain/repositories/image_storage.dart';

/// Copies receipt photos out of OS temporary caches into an application-owned
/// `receipt_images/` directory so images survive cache eviction, and supports
/// startup/manual orphan garbage collection.
class LocalImageStorage implements ImageStorage {
  LocalImageStorage({Future<Directory> Function()? baseDirectoryProvider})
    : _baseDirectoryProvider =
          baseDirectoryProvider ?? getApplicationDocumentsDirectory;

  static const String _imagesSubdir = 'receipt_images';

  final Future<Directory> Function() _baseDirectoryProvider;

  Future<Directory> _ensureImagesDir() async {
    final baseDir = await _baseDirectoryProvider();
    final imagesDir = Directory(p.join(baseDir.path, _imagesSubdir));
    if (!await imagesDir.exists()) {
      await imagesDir.create(recursive: true);
    }
    return imagesDir;
  }

  @override
  Future<String> persistImage({
    required String sourcePath,
    required String receiptId,
  }) async {
    final sourceFile = File(sourcePath);
    if (!await sourceFile.exists()) {
      throw FileSystemException('Source image file does not exist', sourcePath);
    }

    final imagesDir = await _ensureImagesDir();
    final normalizedImagesDir = p.normalize(imagesDir.path);
    final normalizedSource = p.normalize(sourcePath);

    // If the file already lives in our managed directory, avoid duplicating it.
    if (p.isWithin(normalizedImagesDir, normalizedSource)) {
      return normalizedSource;
    }

    final rawExt = p.extension(sourcePath).toLowerCase();
    final ext = rawExt.isEmpty ? '.jpg' : rawExt;
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final destPath = p.join(normalizedImagesDir, '${receiptId}_$timestamp$ext');

    await sourceFile.copy(destPath);
    return destPath;
  }

  @override
  Future<void> deleteImage(String? storedPath) async {
    if (storedPath == null || storedPath.isEmpty) return;

    final imagesDir = await _ensureImagesDir();
    final normalizedImagesDir = p.normalize(imagesDir.path);
    final normalizedTarget = p.normalize(storedPath);

    // Safety guard: only delete files inside the managed receipt_images folder.
    if (!p.isWithin(normalizedImagesDir, normalizedTarget)) {
      return;
    }

    final file = File(normalizedTarget);
    if (await file.exists()) {
      try {
        await file.delete();
      } on PathNotFoundException {
        // Already deleted concurrently.
      }
    }
  }

  @override
  Future<bool> exists(String? storedPath) async {
    if (storedPath == null || storedPath.isEmpty) return false;
    return File(storedPath).exists();
  }

  @override
  Future<int> purgeOrphanedImages(Set<String> activeImagePaths) async {
    final imagesDir = await _ensureImagesDir();
    final normalizedActive = activeImagePaths
        .where((path) => path.isNotEmpty)
        .map((path) => p.normalize(path).toLowerCase())
        .toSet();

    var deletedCount = 0;
    await for (final entity in imagesDir.list(followLinks: false)) {
      if (entity is! File) continue;
      final normalizedCandidate = p.normalize(entity.path).toLowerCase();
      if (!normalizedActive.contains(normalizedCandidate)) {
        try {
          await entity.delete();
          deletedCount++;
        } on PathNotFoundException {
          // Ignore concurrent removals.
        }
      }
    }
    return deletedCount;
  }
}
