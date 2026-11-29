import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import '../../domain/entities/ocr_document.dart';
import '../../domain/repositories/ocr_engine.dart';

/// Google ML Kit on-device implementation of [OcrEngine] preserving line-level
/// 2D bounding boxes for downstream spatial row reconstruction.
class MlKitOcrEngine implements OcrEngine {
  MlKitOcrEngine({TextRecognizer? recognizer})
    : _recognizer = recognizer ?? TextRecognizer();

  final TextRecognizer _recognizer;
  bool _disposed = false;

  @override
  Future<OcrDocument> recognizeDocument(String imagePath) async {
    final inputImage = InputImage.fromFilePath(imagePath);
    final result = await _recognizer.processImage(inputImage);

    final lines = <OcrLine>[];
    for (final block in result.blocks) {
      for (final line in block.lines) {
        final rect = line.boundingBox;
        lines.add(
          OcrLine(
            text: line.text,
            boundingBox: OcrBoundingBox(
              left: rect.left,
              top: rect.top,
              right: rect.right,
              bottom: rect.bottom,
            ),
          ),
        );
      }
    }

    return OcrDocument(rawText: result.text, lines: lines);
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    await _recognizer.close();
  }
}
