import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:receipt_keeper/domain/entities/ocr_document.dart';
import 'package:receipt_keeper/domain/services/receipt_text_parser.dart';

class _FieldMetrics {
  int tp = 0;
  int fp = 0;
  int fn = 0;

  double get precision => (tp + fp) == 0 ? 1.0 : tp / (tp + fp);
  double get recall => (tp + fn) == 0 ? 1.0 : tp / (tp + fn);
  double get f1 => (precision + recall) == 0
      ? 0.0
      : (2 * precision * recall) / (precision + recall);
}

void main() {
  test(
    'Empirical OCR parser benchmark across 42 TR/EN receipt fixtures',
    () async {
      final fixtureFile = File('test/benchmarks/fixtures/receipt_corpus.json');
      expect(fixtureFile.existsSync(), isTrue);

      final corpus =
          (jsonDecode(await fixtureFile.readAsString()) as List<dynamic>)
              .cast<Map<String, dynamic>>();
      expect(corpus.length, greaterThanOrEqualTo(40));

      final refDate = DateTime(2026, 11, 30);
      final metrics = <String, _FieldMetrics>{
        'store': _FieldMetrics(),
        'date': _FieldMetrics(),
        'amount': _FieldMetrics(),
        'currency': _FieldMetrics(),
        'warrantyMonths': _FieldMetrics(),
        'serialNumber': _FieldMetrics(),
      };

      final latenciesMicros = <int>[];
      final failures = <String>[];

      void scoreField<T>({
        required String fieldName,
        required String fixtureId,
        required T? expected,
        required T? actual,
        required bool Function(T expected, T actual) isMatch,
      }) {
        final m = metrics[fieldName]!;
        if (expected == null && actual == null) return;
        if (expected != null && actual != null && isMatch(expected, actual)) {
          m.tp++;
        } else if (expected == null && actual != null) {
          m.fp++;
          failures.add('$fixtureId[$fieldName]: expected null, got $actual');
        } else if (expected != null && actual == null) {
          m.fn++;
          failures.add('$fixtureId[$fieldName]: expected $expected, got null');
        } else {
          // Wrong predicted value counts as both FP and FN.
          m.fp++;
          m.fn++;
          failures.add(
            '$fixtureId[$fieldName]: expected $expected, got $actual',
          );
        }
      }

      for (final item in corpus) {
        final id = item['id'] as String;
        final expected = item['expected'] as Map<String, dynamic>;

        final OcrDocument doc;
        if (item.containsKey('spatialLines')) {
          final rawSpatial = (item['spatialLines'] as List<dynamic>)
              .cast<Map<String, dynamic>>();
          final lines = rawSpatial.map((entry) {
            final box = (entry['box'] as List<dynamic>)
                .map((n) => (n as num).toDouble())
                .toList();
            return OcrLine(
              text: entry['text'] as String,
              boundingBox: OcrBoundingBox(
                left: box[0],
                top: box[1],
                right: box[2],
                bottom: box[3],
              ),
            );
          }).toList();
          doc = OcrDocument(
            rawText: lines.map((l) => l.text).join('\n'),
            lines: lines,
          );
        } else {
          doc = OcrDocument.fromRawText(item['rawText'] as String);
        }

        final parsed = ReceiptTextParser.parse(doc, referenceDate: refDate);
        latenciesMicros.add(parsed.parseDuration.inMicroseconds);

        scoreField<String>(
          fieldName: 'store',
          fixtureId: id,
          expected: expected['store'] as String?,
          actual: parsed.storeName?.value,
          isMatch: (exp, act) => act.toLowerCase().contains(exp.toLowerCase()),
        );

        final expectedDateStr = expected['date'] as String?;
        final expectedDate = expectedDateStr != null
            ? DateTime.parse(expectedDateStr)
            : null;
        scoreField<DateTime>(
          fieldName: 'date',
          fixtureId: id,
          expected: expectedDate,
          actual: parsed.purchaseDate?.value,
          isMatch: (exp, act) =>
              exp.year == act.year &&
              exp.month == act.month &&
              exp.day == act.day,
        );

        scoreField<double>(
          fieldName: 'amount',
          fixtureId: id,
          expected: (expected['amount'] as num?)?.toDouble(),
          actual: parsed.amount?.value,
          isMatch: (exp, act) => (exp - act).abs() <= 0.01,
        );

        scoreField<String>(
          fieldName: 'currency',
          fixtureId: id,
          expected: expected['currency'] as String?,
          actual: parsed.currency?.value,
          isMatch: (exp, act) => exp == act,
        );

        scoreField<int>(
          fieldName: 'warrantyMonths',
          fixtureId: id,
          expected: (expected['warrantyMonths'] as num?)?.toInt(),
          actual: parsed.warrantyMonths?.value,
          isMatch: (exp, act) => exp == act,
        );

        scoreField<String>(
          fieldName: 'serialNumber',
          fixtureId: id,
          expected: expected['serialNumber'] as String?,
          actual: parsed.serialNumber?.value,
          isMatch: (exp, act) => exp.toUpperCase() == act.toUpperCase(),
        );
      }

      latenciesMicros.sort();
      final meanMs =
          latenciesMicros.reduce((a, b) => a + b) /
          latenciesMicros.length /
          1000.0;
      final p95Ms =
          latenciesMicros[(latenciesMicros.length * 0.95).floor().clamp(
            0,
            latenciesMicros.length - 1,
          )] /
          1000.0;
      final macroF1 =
          metrics.values.map((m) => m.f1).reduce((a, b) => a + b) /
          metrics.length;

      // Print reproducible benchmark telemetry table.
      // ignore: avoid_print
      print('\n=== ReceiptTextParser Benchmark (N=${corpus.length}) ===');
      for (final entry in metrics.entries) {
        final m = entry.value;
        // ignore: avoid_print
        print(
          '${entry.key.padRight(15)} | TP=${m.tp.toString().padLeft(2)} FP=${m.fp} FN=${m.fn} '
          '| P=${(m.precision * 100).toStringAsFixed(1)}% '
          'R=${(m.recall * 100).toStringAsFixed(1)}% '
          'F1=${(m.f1 * 100).toStringAsFixed(1)}%',
        );
      }
      // ignore: avoid_print
      print(
        'Macro F1: ${(macroF1 * 100).toStringAsFixed(2)}% | '
        'Mean latency: ${meanMs.toStringAsFixed(3)} ms | '
        'P95 latency: ${p95Ms.toStringAsFixed(3)} ms',
      );
      if (failures.isNotEmpty) {
        // ignore: avoid_print
        print('Mismatches (${failures.length}):\n  ${failures.join('\n  ')}');
      }

      // Enforce regression floors in CI.
      expect(metrics['date']!.f1, greaterThanOrEqualTo(0.95));
      expect(metrics['amount']!.f1, greaterThanOrEqualTo(0.95));
      expect(metrics['currency']!.f1, greaterThanOrEqualTo(0.95));
      expect(metrics['store']!.f1, greaterThanOrEqualTo(0.90));
      expect(metrics['warrantyMonths']!.f1, greaterThanOrEqualTo(0.95));
      expect(metrics['serialNumber']!.f1, greaterThanOrEqualTo(0.95));
      expect(macroF1, greaterThanOrEqualTo(0.95));
    },
  );
}
