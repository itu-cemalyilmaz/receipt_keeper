import 'dart:io';
import 'dart:isolate';

import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Pure-Dart, isolate-offloaded receipt image preprocessor supporting
/// 90-degree rotation, outer-margin trimming, and high-contrast thermal
/// document enhancement to improve on-device ML Kit OCR accuracy.
class ReceiptImageProcessor {
  ReceiptImageProcessor({Future<Directory> Function()? tempDirectoryProvider})
    : _tempDirectoryProvider = tempDirectoryProvider ?? getTemporaryDirectory;

  final Future<Directory> Function() _tempDirectoryProvider;

  /// Processes [sourcePath] in a background Dart `Isolate` and writes a new
  /// enhanced JPEG file into the temporary directory, returning its path.
  Future<String> processImage({
    required String sourcePath,
    int quarterTurns = 0,
    bool trimMargins = false,
    bool enhanceForOcr = false,
    int maxDimension = 1800,
    int jpegQuality = 86,
  }) async {
    final normalizedTurns = ((quarterTurns % 4) + 4) % 4;
    if (normalizedTurns == 0 && !trimMargins && !enhanceForOcr) {
      return sourcePath;
    }

    final tempDir = await _tempDirectoryProvider();
    if (!await tempDir.exists()) {
      await tempDir.create(recursive: true);
    }

    final outPath = p.join(
      tempDir.path,
      'scan_${DateTime.now().millisecondsSinceEpoch}.jpg',
    );

    await Isolate.run(
      () => _processInIsolate(
        sourcePath: sourcePath,
        outputPath: outPath,
        quarterTurns: normalizedTurns,
        trimMargins: trimMargins,
        enhanceForOcr: enhanceForOcr,
        maxDimension: maxDimension,
        jpegQuality: jpegQuality,
      ),
    );

    return outPath;
  }
}

void _processInIsolate({
  required String sourcePath,
  required String outputPath,
  required int quarterTurns,
  required bool trimMargins,
  required bool enhanceForOcr,
  required int maxDimension,
  required int jpegQuality,
}) {
  final sourceFile = File(sourcePath);
  if (!sourceFile.existsSync()) {
    throw FileSystemException('Source receipt image not found', sourcePath);
  }

  final decoded = img.decodeImage(sourceFile.readAsBytesSync());
  if (decoded == null) {
    throw FormatException('Unsupported or corrupted image: $sourcePath');
  }

  var working = img.bakeOrientation(decoded);

  // 1. Rotate by 90-degree increments.
  if (quarterTurns != 0) {
    working = img.copyRotate(working, angle: quarterTurns * 90);
  }

  // 2. Trim uniform outer background borders (e.g. desk/table margins).
  if (trimMargins) {
    final trimmed = img.trim(
      working,
      mode: img.TrimMode.topLeftColor,
      sides: img.Trim.all,
    );
    // Keep trimmed result only when it retains a reasonable receipt footprint.
    if (trimmed.width >= 60 && trimmed.height >= 60) {
      working = trimmed;
    } else if (working.width > 120 && working.height > 120) {
      // Gentle 6% uniform edge trim fallback when background is textured.
      final dx = (working.width * 0.06).round();
      final dy = (working.height * 0.06).round();
      working = img.copyCrop(
        working,
        x: dx,
        y: dy,
        width: working.width - dx * 2,
        height: working.height - dy * 2,
      );
    }
  }

  // 3. Bound resolution to prevent excessive memory / storage overhead.
  if (working.width > maxDimension || working.height > maxDimension) {
    working = working.width >= working.height
        ? img.copyResize(working, width: maxDimension)
        : img.copyResize(working, height: maxDimension);
  }

  // 4. High-contrast grayscale + unsharp mask filter for thermal receipts.
  if (enhanceForOcr) {
    working = img.grayscale(working);
    working = img.contrast(working, contrast: 155);
    working = img.convolution(
      working,
      filter: const [0, -1, 0, -1, 5, -1, 0, -1, 0],
      div: 1,
    );
  }

  final encoded = img.encodeJpg(working, quality: jpegQuality);
  File(outputPath).writeAsBytesSync(encoded, flush: true);
}
