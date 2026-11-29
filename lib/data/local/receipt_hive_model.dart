import 'package:hive_ce/hive.dart';

import '../../domain/entities/receipt.dart';
import '../../domain/entities/receipt_category.dart';

part 'receipt_hive_model.g.dart';

/// Persistence DTO stored inside the Hive CE `receipts` box.
///
/// Field indices 0..5 are preserved from schema v1; indices 6..13 were added
/// in schema v2 with nullable/default fallbacks for seamless backward
/// compatibility.
@HiveType(typeId: 0)
class ReceiptHiveModel extends HiveObject {
  ReceiptHiveModel({
    required this.id,
    required this.title,
    required this.purchaseDate,
    required this.warrantyMonths,
    this.imagePath,
    this.notes,
    this.storeName,
    this.categoryKey,
    this.amount,
    this.currency,
    this.serialNumber,
    this.extractedOcrText,
    this.createdAt,
    this.updatedAt,
  });

  @HiveField(0)
  String id;

  @HiveField(1)
  String title;

  @HiveField(2)
  DateTime purchaseDate;

  @HiveField(3)
  int warrantyMonths;

  @HiveField(4)
  String? imagePath;

  @HiveField(5)
  String? notes;

  @HiveField(6)
  String? storeName;

  @HiveField(7)
  String? categoryKey;

  @HiveField(8)
  double? amount;

  @HiveField(9)
  String? currency;

  @HiveField(10)
  String? serialNumber;

  @HiveField(11)
  String? extractedOcrText;

  @HiveField(12)
  DateTime? createdAt;

  @HiveField(13)
  DateTime? updatedAt;

  Receipt toDomain() => Receipt(
    id: id,
    title: title,
    purchaseDate: purchaseDate,
    warrantyMonths: warrantyMonths,
    imagePath: imagePath,
    notes: notes,
    storeName: storeName,
    category: ReceiptCategory.fromStorageKey(categoryKey),
    amount: amount,
    currency: currency ?? 'TRY',
    serialNumber: serialNumber,
    extractedOcrText: extractedOcrText,
    createdAt: createdAt ?? purchaseDate,
    updatedAt: updatedAt ?? purchaseDate,
  );

  static ReceiptHiveModel fromDomain(Receipt receipt) => ReceiptHiveModel(
    id: receipt.id,
    title: receipt.title,
    purchaseDate: receipt.purchaseDate,
    warrantyMonths: receipt.warrantyMonths,
    imagePath: receipt.imagePath,
    notes: receipt.notes,
    storeName: receipt.storeName,
    categoryKey: receipt.category.storageKey,
    amount: receipt.amount,
    currency: receipt.currency,
    serialNumber: receipt.serialNumber,
    extractedOcrText: receipt.extractedOcrText,
    createdAt: receipt.createdAt,
    updatedAt: receipt.updatedAt,
  );
}
