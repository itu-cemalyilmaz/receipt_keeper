import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:receipt_keeper/data/local/hive_init.dart';
import 'package:receipt_keeper/data/local/hive_receipt_repository.dart';
import 'package:receipt_keeper/data/local/receipt_hive_model.dart';
import 'package:receipt_keeper/domain/entities/receipt.dart';

void main() {
  late Directory tempDir;
  late Box<ReceiptHiveModel> box;
  late HiveReceiptRepository repository;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('receipt_keeper_hive_test');
    box = await initHive(testDirectoryPath: tempDir.path);
    repository = HiveReceiptRepository(box);
  });

  tearDown(() async {
    await Hive.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test(
    'saves, retrieves, updates, and deletes receipts sorted by expiry',
    () async {
      final later = Receipt(
        id: 'r-2',
        title: 'Monitor',
        purchaseDate: DateTime(2025, 6, 1),
        warrantyMonths: 36,
        notes: 'Extended warranty',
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
      expect(repository.getById('r-2')?.notes, 'Extended warranty');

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

      // Wait for initial empty emission.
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
