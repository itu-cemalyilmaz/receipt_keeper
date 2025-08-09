import 'package:hive/hive.dart';

part 'receipt.g.dart';

@HiveType(typeId: 0)
class Receipt extends HiveObject {
  @HiveField(0)
  late String id;

  @HiveField(1)
  late String title;

  @HiveField(2)
  late DateTime purchaseDate;

  @HiveField(3)
  late int warrantyMonths;

  @HiveField(4)
  String? imagePath;

  @HiveField(5)
  String? notes;

  /// Garanti bitiş tarihi
  DateTime get expiryDate =>
      DateTime(purchaseDate.year, purchaseDate.month + warrantyMonths, purchaseDate.day);

  /// Süre doldu mu?
  bool get isExpired => DateTime.now().isAfter(expiryDate);
}
