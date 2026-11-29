/// Typed product categories for organizing receipts and warranty coverage.
enum ReceiptCategory {
  electronics('electronics'),
  appliances('appliances'),
  furniture('furniture'),
  clothing('clothing'),
  automotive('automotive'),
  other('other');

  const ReceiptCategory(this.storageKey);

  /// Stable persistence key stored in Hive and JSON backups (independent of
  /// enum declaration order).
  final String storageKey;

  static ReceiptCategory fromStorageKey(String? key) {
    if (key == null) return ReceiptCategory.other;
    for (final value in ReceiptCategory.values) {
      if (value.storageKey == key) return value;
    }
    return ReceiptCategory.other;
  }
}
