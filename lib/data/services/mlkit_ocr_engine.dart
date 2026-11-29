import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import '../../domain/repositories/ocr_engine.dart';

/// Google ML Kit on-device implementation of [OcrEngine].
class MlKitOcrEngine implements OcrEngine {
  MlKitOcrEngine({TextRecognizer? recognizer})
    : _recognizer = recognizer ?? TextRecognizer();

  final TextRecognizer _recognizer;
  bool _disposed = false;

  @override
  Future<String> extractText(String imagePath) async {
    final inputImage = InputImage.fromFilePath(imagePath);
    final result = await _recognizer.processImage(inputImage);
    return result.text;
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    await _recognizer.close();
  }
}
