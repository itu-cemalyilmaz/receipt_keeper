import 'package:meta/meta.dart';

import '../services/warranty_calculator.dart';
import 'receipt_category.dart';
import 'warranty_status.dart';

/// Supported currency codes for purchase amount tracking.
const List<String> supportedCurrencies = ['TRY', 'USD', 'EUR', 'GBP'];

/// Immutable pure-Dart domain entity representing a stored purchase receipt,
/// its warranty coverage, primary photo, and optional extra attachments
/// (additional photos or e-Archive PDF invoices).
@immutable
class Receipt {
  Receipt({
    required this.id,
    required this.title,
    required DateTime purchaseDate,
    required this.warrantyMonths,
    this.imagePath,
    List<String> attachmentPaths = const [],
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
       attachmentPaths = List<String>.unmodifiable(attachmentPaths),
       createdAt = createdAt ?? WarrantyCalculator.dateOnly(purchaseDate),
       updatedAt = updatedAt ?? WarrantyCalculator.dateOnly(purchaseDate);

  final String id;
  final String title;
  final DateTime purchaseDate;
  final int warrantyMonths;

  /// Precomputed month-end safe warranty expiration date (O(1) access).
  final DateTime expiryDate;

  final String? imagePath;

  /// Additional attached files (extra warranty photos or e-Archive `.pdf` files).
  final List<String> attachmentPaths;

  final String? notes;
  final String? storeName;
  final ReceiptCategory category;
  final double? amount;
  final String currency;
  final String? serialNumber;
  final String? extractedOcrText;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// All managed media file paths belonging to this receipt (primary + extras).
  List<String> get allMediaPaths => [
    if (imagePath != null && imagePath!.isNotEmpty) imagePath!,
    ...attachmentPaths,
  ];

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
    List<String>? attachmentPaths,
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
      attachmentPaths: attachmentPaths ?? this.attachmentPaths,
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
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! Receipt) return false;
    if (id != other.id ||
        title != other.title ||
        purchaseDate != other.purchaseDate ||
        warrantyMonths != other.warrantyMonths ||
        imagePath != other.imagePath ||
        notes != other.notes ||
        storeName != other.storeName ||
        category != other.category ||
        amount != other.amount ||
        currency != other.currency ||
        serialNumber != other.serialNumber ||
        extractedOcrText != other.extractedOcrText ||
        createdAt != other.createdAt ||
        updatedAt != other.updatedAt ||
        attachmentPaths.length != other.attachmentPaths.length) {
      return false;
    }
    for (var i = 0; i < attachmentPaths.length; i++) {
      if (attachmentPaths[i] != other.attachmentPaths[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    id,
    title,
    purchaseDate,
    warrantyMonths,
    imagePath,
    Object.hashAll(attachmentPaths),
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
