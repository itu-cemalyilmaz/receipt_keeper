import 'package:hive_ce/hive.dart';

import '../../domain/entities/receipt.dart';

part 'receipt_hive_model.g.dart';

/// Persistence DTO stored inside the Hive CE `receipts` box.
///
/// Field indices 0..5 are intentionally preserved for backward compatibility
/// with existing on-device Hive boxes.
@HiveType(typeId: 0)
class ReceiptHiveModel extends HiveObject {
  ReceiptHiveModel({
    required this.id,
    required this.title,
    required this.purchaseDate,
    required this.warrantyMonths,
    this.imagePath,
    this.notes,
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

  Receipt toDomain() => Receipt(
    id: id,
    title: title,
    purchaseDate: purchaseDate,
    warrantyMonths: warrantyMonths,
    imagePath: imagePath,
    notes: notes,
  );

  static ReceiptHiveModel fromDomain(Receipt receipt) => ReceiptHiveModel(
    id: receipt.id,
    title: receipt.title,
    purchaseDate: receipt.purchaseDate,
    warrantyMonths: receipt.warrantyMonths,
    imagePath: receipt.imagePath,
    notes: receipt.notes,
  );
}
