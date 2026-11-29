/// Contract for on-device optical character recognition (OCR).
abstract interface class OcrEngine {
  /// Extracts recognized text from the image located at [imagePath].
  Future<String> extractText(String imagePath);

  /// Releases native OCR resources.
  Future<void> dispose();
}
