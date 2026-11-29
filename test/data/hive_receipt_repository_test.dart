import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:receipt_keeper/data/local/hive_init.dart';
import 'package:receipt_keeper/data/local/hive_receipt_repository.dart';
import 'package:receipt_keeper/domain/entities/receipt.dart';
import 'package:receipt_keeper/domain/entities/receipt_category.dart';

void main() {
  late Directory tempDir;
  late HiveReceiptRepository repository;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('receipt_keeper_hive_test');
    final bootstrap = await initHive(testDirectoryPath: tempDir.path);
    repository = HiveReceiptRepository(bootstrap.receiptsBox);
  });

  tearDown(() async {
    await Hive.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test(
    'saves, retrieves, updates, and deletes schema v2 receipts sorted by expiry',
    () async {
      final later = Receipt(
        id: 'r-2',
        title: 'Monitor',
        storeName: 'Vatan',
        category: ReceiptCategory.electronics,
        purchaseDate: DateTime(2025, 6, 1),
        warrantyMonths: 36,
        amount: 12499.90,
        currency: 'TRY',
        serialNumber: 'MON-2025-01',
        notes: 'Extended warranty',
        extractedOcrText: 'VATAN BILGISAYAR TOPLAM 12499,90',
      );
      final earlier = Receipt(
        id: 'r-1',
        title: 'Headphones',
        purchaseDate: DateTime(2025, 1, 10),
        warrantyMonths: 12,
      );

      await repository.save(later);
      await repository.save(earlier);

      final all = repository.getAll();
      expect(all.map((r) => r.id), ['r-1', 'r-2']);

      final reloaded = repository.getById('r-2')!;
      expect(reloaded.storeName, 'Vatan');
      expect(reloaded.category, ReceiptCategory.electronics);
      expect(reloaded.amount, closeTo(12499.90, 0.001));
      expect(reloaded.currency, 'TRY');
      expect(reloaded.serialNumber, 'MON-2025-01');
      expect(reloaded.notes, 'Extended warranty');
      expect(reloaded.extractedOcrText, contains('VATAN'));

      final updated = earlier.copyWith(title: 'Studio Headphones');
      await repository.save(updated);
      expect(repository.getById('r-1')?.title, 'Studio Headphones');

      await repository.delete('r-1');
      expect(repository.getById('r-1'), isNull);
      expect(repository.getAll().length, 1);
    },
  );

  test(
    'watchAll emits immediately and reacts to subsequent mutations',
    () async {
      final emissions = <List<String>>[];
      final sub = repository.watchAll().listen(
        (list) => emissions.add(list.map((r) => r.id).toList()),
      );

      await Future<void>.delayed(const Duration(milliseconds: 50));

      await repository.save(
        Receipt(
          id: 'r-1',
          title: 'Laptop',
          purchaseDate: DateTime(2025, 5, 1),
          warrantyMonths: 24,
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));

      await repository.delete('r-1');
      await Future<void>.delayed(const Duration(milliseconds: 50));

      await sub.cancel();

      expect(emissions.first, isEmpty);
      expect(emissions, contains(equals(['r-1'])));
      expect(emissions.last, isEmpty);
    },
  );
}
