import 'package:meta/meta.dart';

/// A single deterministically extracted receipt field annotated with an
/// explainable confidence score (`0.0–1.0`) and originating text span.
@immutable
class ExtractedField<T> {
  const ExtractedField({
    required this.value,
    required this.confidence,
    required this.sourceLine,
  });

  final T value;
  final double confidence;
  final String sourceLine;

  @override
  String toString() =>
      'ExtractedField(value: $value, confidence: ${confidence.toStringAsFixed(2)})';
}

/// Structured output of [ReceiptTextParser] containing extracted metadata,
/// spatially reconstructed transcript, and deterministic parse latency.
@immutable
class ParsedReceipt {
  const ParsedReceipt({
    required this.reconstructedText,
    required this.parseDuration,
    this.storeName,
    this.purchaseDate,
    this.amount,
    this.currency,
    this.warrantyMonths,
    this.serialNumber,
  });

  final String reconstructedText;
  final Duration parseDuration;
  final ExtractedField<String>? storeName;
  final ExtractedField<DateTime>? purchaseDate;
  final ExtractedField<double>? amount;
  final ExtractedField<String>? currency;
  final ExtractedField<int>? warrantyMonths;
  final ExtractedField<String>? serialNumber;

  bool get hasAnyExtraction =>
      storeName != null ||
      purchaseDate != null ||
      amount != null ||
      warrantyMonths != null ||
      serialNumber != null;
}
