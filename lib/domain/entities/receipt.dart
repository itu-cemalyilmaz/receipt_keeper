import 'package:meta/meta.dart';

import '../services/warranty_calculator.dart';
import 'receipt_category.dart';
import 'warranty_status.dart';

/// Supported currency codes for purchase amount tracking.
const List<String> supportedCurrencies = ['TRY', 'USD', 'EUR', 'GBP'];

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
    this.storeName,
    this.category = ReceiptCategory.other,
    this.amount,
    this.currency = 'TRY',
    this.serialNumber,
    this.extractedOcrText,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) : purchaseDate = WarrantyCalculator.dateOnly(purchaseDate),
       expiryDate = WarrantyCalculator.addMonths(purchaseDate, warrantyMonths),
       createdAt = createdAt ?? WarrantyCalculator.dateOnly(purchaseDate),
       updatedAt = updatedAt ?? WarrantyCalculator.dateOnly(purchaseDate);

  final String id;
  final String title;
  final DateTime purchaseDate;
  final int warrantyMonths;

  /// Precomputed month-end safe warranty expiration date (O(1) access).
  final DateTime expiryDate;

  final String? imagePath;
  final String? notes;
  final String? storeName;
  final ReceiptCategory category;
  final double? amount;
  final String currency;
  final String? serialNumber;
  final String? extractedOcrText;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Evaluates the current warranty status relative to [referenceDate] using
  /// the precomputed [expiryDate].
  WarrantyStatus warrantyStatus({
    DateTime? referenceDate,
    int expiringSoonThresholdDays =
        WarrantyCalculator.defaultExpiringSoonThresholdDays,
  }) {
    return WarrantyCalculator.evaluateExpiry(
      expiryDate: expiryDate,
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
    String? storeName,
    bool clearStoreName = false,
    ReceiptCategory? category,
    double? amount,
    bool clearAmount = false,
    String? currency,
    String? serialNumber,
    bool clearSerialNumber = false,
    String? extractedOcrText,
    bool clearExtractedOcrText = false,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Receipt(
      id: id ?? this.id,
      title: title ?? this.title,
      purchaseDate: purchaseDate ?? this.purchaseDate,
      warrantyMonths: warrantyMonths ?? this.warrantyMonths,
      imagePath: clearImagePath ? null : (imagePath ?? this.imagePath),
      notes: clearNotes ? null : (notes ?? this.notes),
      storeName: clearStoreName ? null : (storeName ?? this.storeName),
      category: category ?? this.category,
      amount: clearAmount ? null : (amount ?? this.amount),
      currency: currency ?? this.currency,
      serialNumber: clearSerialNumber
          ? null
          : (serialNumber ?? this.serialNumber),
      extractedOcrText: clearExtractedOcrText
          ? null
          : (extractedOcrText ?? this.extractedOcrText),
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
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
          notes == other.notes &&
          storeName == other.storeName &&
          category == other.category &&
          amount == other.amount &&
          currency == other.currency &&
          serialNumber == other.serialNumber &&
          extractedOcrText == other.extractedOcrText &&
          createdAt == other.createdAt &&
          updatedAt == other.updatedAt;

  @override
  int get hashCode => Object.hash(
    id,
    title,
    purchaseDate,
    warrantyMonths,
    imagePath,
    notes,
    storeName,
    category,
    amount,
    currency,
    serialNumber,
    extractedOcrText,
    createdAt,
    updatedAt,
  );

  @override
  String toString() =>
      'Receipt(id: $id, title: $title, store: $storeName, purchaseDate: $purchaseDate, warrantyMonths: $warrantyMonths)';
}
