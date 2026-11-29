import 'package:hive_ce/hive.dart';

import '../../domain/entities/receipt.dart';
import '../../domain/repositories/receipt_repository.dart';
import 'receipt_hive_model.dart';

/// Hive CE implementation of [ReceiptRepository] exposing reactive updates via
/// Hive box watch streams.
class HiveReceiptRepository implements ReceiptRepository {
  HiveReceiptRepository(this._box);

  final Box<ReceiptHiveModel> _box;

  @override
  List<Receipt> getAll() {
    final receipts = _box.values.map((model) => model.toDomain()).toList();
    receipts.sort((a, b) => a.expiryDate.compareTo(b.expiryDate));
    return receipts;
  }

  @override
  Receipt? getById(String id) => _box.get(id)?.toDomain();

  @override
  Stream<List<Receipt>> watchAll() {
    return Stream<List<Receipt>>.multi((controller) {
      controller.add(getAll());
      final subscription = _box.watch().listen(
        (_) => controller.add(getAll()),
        onError: controller.addError,
      );
      controller.onCancel = subscription.cancel;
    });
  }

  @override
  Future<void> save(Receipt receipt) {
    return _box.put(receipt.id, ReceiptHiveModel.fromDomain(receipt));
  }

  @override
  Future<void> delete(String id) => _box.delete(id);
}
