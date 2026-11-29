import 'package:meta/meta.dart';

import '../services/warranty_calculator.dart';
import 'warranty_status.dart';

/// Immutable pure-Dart domain entity representing a stored purchase receipt
/// and its associated warranty coverage.
@immutable
class Receipt {
  Receipt({
    required this.id,
    required this.title,
    required DateTime purchaseDate,
    required this.warrantyMonths,
    this.imagePath,
    this.notes,
  }) : purchaseDate = WarrantyCalculator.dateOnly(purchaseDate);

  final String id;
  final String title;
  final DateTime purchaseDate;
  final int warrantyMonths;
  final String? imagePath;
  final String? notes;

  /// Month-end safe warranty expiration date.
  DateTime get expiryDate =>
      WarrantyCalculator.addMonths(purchaseDate, warrantyMonths);

  /// Evaluates the current warranty status relative to [referenceDate].
  WarrantyStatus warrantyStatus({
    DateTime? referenceDate,
    int expiringSoonThresholdDays =
        WarrantyCalculator.defaultExpiringSoonThresholdDays,
  }) {
    return WarrantyCalculator.evaluate(
      purchaseDate: purchaseDate,
      warrantyMonths: warrantyMonths,
      referenceDate: referenceDate,
      expiringSoonThresholdDays: expiringSoonThresholdDays,
    );
  }

  /// Convenience check against today's calendar date.
  bool get isExpired => warrantyStatus().isExpired;

  Receipt copyWith({
    String? id,
    String? title,
    DateTime? purchaseDate,
    int? warrantyMonths,
    String? imagePath,
    bool clearImagePath = false,
    String? notes,
    bool clearNotes = false,
  }) {
    return Receipt(
      id: id ?? this.id,
      title: title ?? this.title,
      purchaseDate: purchaseDate ?? this.purchaseDate,
      warrantyMonths: warrantyMonths ?? this.warrantyMonths,
      imagePath: clearImagePath ? null : (imagePath ?? this.imagePath),
      notes: clearNotes ? null : (notes ?? this.notes),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Receipt &&
          id == other.id &&
          title == other.title &&
          purchaseDate == other.purchaseDate &&
          warrantyMonths == other.warrantyMonths &&
          imagePath == other.imagePath &&
          notes == other.notes;

  @override
  int get hashCode =>
      Object.hash(id, title, purchaseDate, warrantyMonths, imagePath, notes);

  @override
  String toString() =>
      'Receipt(id: $id, title: $title, purchaseDate: $purchaseDate, warrantyMonths: $warrantyMonths)';
}
