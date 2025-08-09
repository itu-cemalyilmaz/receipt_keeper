import 'package:hive_flutter/hive_flutter.dart';
import 'package:receipt_keeper/data/models/receipt.dart';

class ReceiptRepository {
  final _box = Hive.box<Receipt>('receipts');

  List<Receipt> getAll() => _box.values.toList();

  Receipt? getById(String id) => _box.get(id);

  Future<void> add(Receipt receipt) => _box.put(receipt.id, receipt);

  Future<void> delete(String id) => _box.delete(id);
}
