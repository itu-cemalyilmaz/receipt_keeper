import 'dart:math' as math;

import '../entities/ocr_document.dart';

/// Reconstructs logical horizontal rows from 2D OCR bounding boxes.
///
/// Thermal receipts typically print item labels or total headers in the left
/// column and prices in the right column. Raw OCR engines frequently emit
/// these columns as separate vertical text blocks. This algorithm clusters
/// [OcrLine] segments by vertical overlap and Y-centroid proximity, then
/// sorts tokens left-to-right within each row.
abstract final class SpatialLineReconstructor {
  /// Reconstructs ordered logical text lines from [document].
  static List<String> reconstructLines(OcrDocument document) {
    final nonEmpty = document.lines
        .where((line) => line.text.trim().isNotEmpty)
        .toList();
    if (nonEmpty.isEmpty) return const [];

    final bounded = nonEmpty.where((line) => line.boundingBox != null).toList();
    if (bounded.length < 2) {
      return nonEmpty.map((line) => _collapseSpaces(line.text)).toList();
    }

    // Sort top-to-bottom, breaking ties left-to-right.
    bounded.sort((a, b) {
      final yCmp = a.boundingBox!.centerY.compareTo(b.boundingBox!.centerY);
      if (yCmp != 0) return yCmp;
      return a.boundingBox!.left.compareTo(b.boundingBox!.left);
    });

    final heights =
        bounded
            .map((line) => line.boundingBox!.height)
            .where((h) => h > 0)
            .toList()
          ..sort();
    final medianHeight = heights.isEmpty ? 20.0 : heights[heights.length ~/ 2];

    final clusters = <_RowCluster>[];
    for (final line in bounded) {
      final box = line.boundingBox!;
      _RowCluster? bestCluster;
      var bestDistance = double.infinity;

      for (final cluster in clusters) {
        final overlap = cluster.verticalOverlapWith(box);
        final yDelta = (box.centerY - cluster.meanCenterY).abs();
        final tolerance = math.max(
          medianHeight * 0.55,
          math.min(box.height, cluster.meanHeight) * 0.52,
        );

        if (overlap >= 0.45 || yDelta <= tolerance) {
          if (yDelta < bestDistance) {
            bestDistance = yDelta;
            bestCluster = cluster;
          }
        }
      }

      if (bestCluster != null) {
        bestCluster.add(line);
      } else {
        clusters.add(_RowCluster(line));
      }
    }

    clusters.sort((a, b) => a.meanCenterY.compareTo(b.meanCenterY));

    final reconstructed = <String>[];
    for (final cluster in clusters) {
      final rowLines = [...cluster.lines]
        ..sort((a, b) => a.boundingBox!.left.compareTo(b.boundingBox!.left));

      final buffer = StringBuffer();
      for (var i = 0; i < rowLines.length; i++) {
        final token = _collapseSpaces(rowLines[i].text);
        if (i > 0) {
          final prevBox = rowLines[i - 1].boundingBox!;
          final currBox = rowLines[i].boundingBox!;
          final gap = currBox.left - prevBox.right;
          // Insert a double-space column separator when tokens are spatially separated.
          buffer.write(gap > medianHeight * 0.6 ? '  ' : ' ');
        }
        buffer.write(token);
      }
      final joined = buffer.toString().trim();
      if (joined.isNotEmpty) {
        reconstructed.add(joined);
      }
    }

    // Append any unbounded fallback lines that were not part of bounded blocks.
    final unbounded = nonEmpty
        .where((line) => line.boundingBox == null)
        .map((line) => _collapseSpaces(line.text));
    reconstructed.addAll(unbounded);

    return reconstructed;
  }

  static final RegExp _whitespaceRegex = RegExp(r'\s+');

  static String _collapseSpaces(String input) =>
      input.trim().replaceAll(_whitespaceRegex, ' ');
}

class _RowCluster {
  _RowCluster(OcrLine first)
    : lines = [first],
      _top = first.boundingBox!.top,
      _bottom = first.boundingBox!.bottom,
      _sumCenterY = first.boundingBox!.centerY,
      _sumHeight = first.boundingBox!.height;

  final List<OcrLine> lines;
  double _top;
  double _bottom;
  double _sumCenterY;
  double _sumHeight;

  double get meanCenterY => _sumCenterY / lines.length;
  double get meanHeight => _sumHeight / lines.length;

  double verticalOverlapWith(OcrBoundingBox box) {
    final clusterSpan = OcrBoundingBox(
      left: 0,
      top: _top,
      right: 1,
      bottom: _bottom,
    );
    return clusterSpan.verticalOverlapRatio(box);
  }

  void add(OcrLine line) {
    final box = line.boundingBox!;
    lines.add(line);
    _top = math.min(_top, box.top);
    _bottom = math.max(_bottom, box.bottom);
    _sumCenterY += box.centerY;
    _sumHeight += box.height;
  }
}
