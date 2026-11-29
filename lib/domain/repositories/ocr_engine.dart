import '../entities/ocr_document.dart';

/// Contract for on-device optical character recognition (OCR) returning
/// structured text lines with optional 2D spatial bounding boxes.
abstract interface class OcrEngine {
  /// Extracts text and spatial layout metadata from the image at [imagePath].
  Future<OcrDocument> recognizeDocument(String imagePath);

  /// Releases native OCR resources.
  Future<void> dispose();
}
