import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:receipt_keeper/data/services/receipt_image_processor.dart';

void main() {
  late Directory tempDir;
  late ReceiptImageProcessor processor;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('receipt_img_proc_test_');
    processor = ReceiptImageProcessor(
      tempDirectoryProvider: () async => tempDir,
    );
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test(
    'returns original path immediately when no edits are requested',
    () async {
      final src = File(p.join(tempDir.path, 'noop.jpg'));
      await src.writeAsBytes([1, 2, 3]);

      final out = await processor.processImage(sourcePath: src.path);
      expect(out, src.path);
    },
  );

  test(
    'rotates 90 degrees, trims outer border, and enhances contrast in isolate',
    () async {
      // 200x120 dark desk canvas with a 120x80 white receipt centered inside.
      final canvas = img.Image(width: 200, height: 120);
      img.fill(canvas, color: img.ColorRgb8(20, 20, 20));
      img.fillRect(
        canvas,
        x1: 40,
        y1: 20,
        x2: 159,
        y2: 99,
        color: img.ColorRgb8(245, 245, 245),
      );
      final srcFile = File(p.join(tempDir.path, 'desk_receipt.png'));
      await srcFile.writeAsBytes(img.encodePng(canvas));

      final processedPath = await processor.processImage(
        sourcePath: srcFile.path,
        quarterTurns: 1,
        trimMargins: true,
        enhanceForOcr: true,
      );

      expect(processedPath, isNot(srcFile.path));
      final outFile = File(processedPath);
      expect(await outFile.exists(), isTrue);

      final decoded = img.decodeImage(await outFile.readAsBytes())!;
      // After 90-degree rotation + border trim, width (~80) < height (~120).
      expect(decoded.width, lessThan(decoded.height));
      expect(decoded.width, lessThanOrEqualTo(100));
      expect(decoded.height, lessThanOrEqualTo(140));
    },
  );
}
