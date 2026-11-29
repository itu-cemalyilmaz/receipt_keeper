import '../entities/receipt.dart';

/// Persistence contract for storing and observing [Receipt] entities.
abstract interface class ReceiptRepository {
  /// Returns all persisted receipts.
  List<Receipt> getAll();

  /// Finds a single receipt by [id], or returns `null` if absent.
  Receipt? getById(String id);

  /// Emits the current receipt list immediately and whenever storage changes.
  Stream<List<Receipt>> watchAll();

  /// Inserts or updates [receipt] keyed by `receipt.id`.
  Future<void> save(Receipt receipt);

  /// Deletes the receipt matching [id].
  Future<void> delete(String id);
}
