import 'dart:math' as math;

import 'package:meta/meta.dart';

/// Platform-agnostic 2D bounding box in image pixel coordinates.
@immutable
class OcrBoundingBox {
  const OcrBoundingBox({
    required this.left,
    required this.top,
    required this.right,
    required this.bottom,
  });

  final double left;
  final double top;
  final double right;
  final double bottom;

  double get width => math.max(0, right - left);
  double get height => math.max(0, bottom - top);
  double get centerX => (left + right) / 2.0;
  double get centerY => (top + bottom) / 2.0;

  /// Computes vertical overlap ratio relative to the shorter box's height.
  double verticalOverlapRatio(OcrBoundingBox other) {
    final overlapTop = math.max(top, other.top);
    final overlapBottom = math.min(bottom, other.bottom);
    final overlapHeight = math.max(0.0, overlapBottom - overlapTop);
    final minHeight = math.min(height, other.height);
    if (minHeight <= 0) return 0.0;
    return overlapHeight / minHeight;
  }
}

/// Single recognized line of text with optional 2D spatial bounds.
@immutable
class OcrLine {
  const OcrLine({required this.text, this.boundingBox});

  final String text;
  final OcrBoundingBox? boundingBox;
}

/// Platform-agnostic OCR output produced by any [OcrEngine] implementation.
@immutable
class OcrDocument {
  const OcrDocument({required this.rawText, required this.lines});

  /// Constructs a text-only [OcrDocument] when spatial coordinates are absent.
  factory OcrDocument.fromRawText(String rawText) {
    final lines = rawText
        .split(RegExp(r'\r?\n'))
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .map((line) => OcrLine(text: line))
        .toList();
    return OcrDocument(rawText: rawText, lines: lines);
  }

  final String rawText;
  final List<OcrLine> lines;

  bool get hasSpatialData => lines.any((line) => line.boundingBox != null);
}
