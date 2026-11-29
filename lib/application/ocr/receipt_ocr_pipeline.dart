import 'dart:isolate';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/ocr_document.dart';
import '../../domain/entities/parsed_receipt.dart';
import '../../domain/repositories/ocr_engine.dart';
import '../../domain/services/receipt_text_parser.dart';
import '../providers/core_providers.dart';

/// Orchestrates on-device OCR extraction via [OcrEngine] and offloads
/// deterministic spatial parsing to a background Dart `Isolate`.
class ReceiptOcrPipeline {
  const ReceiptOcrPipeline(this._ocrEngine);

  final OcrEngine _ocrEngine;

  /// Recognizes text from [imagePath] on-device and parses structured fields
  /// off the main UI isolate.
  Future<ParsedReceipt> scanAndParse(
    String imagePath, {
    bool useIsolate = true,
  }) async {
    final OcrDocument document = await _ocrEngine.recognizeDocument(imagePath);
    if (!useIsolate) {
      return ReceiptTextParser.parse(document);
    }
    return Isolate.run(() => ReceiptTextParser.parse(document));
  }
}

final receiptOcrPipelineProvider = Provider<ReceiptOcrPipeline>((ref) {
  final engine = ref.watch(ocrEngineProvider);
  return ReceiptOcrPipeline(engine);
});
