import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/receipt.dart';
import '../providers/core_providers.dart';

/// Reactive stream of all persisted receipts sorted by nearest expiry date.
final receiptListStreamProvider = StreamProvider<List<Receipt>>((ref) {
  final repo = ref.watch(receiptRepositoryProvider);
  return repo.watchAll();
});

/// Reactive lookup for a single receipt by ID.
final receiptByIdProvider = Provider.family<Receipt?, String>((ref, id) {
  final listAsync = ref.watch(receiptListStreamProvider);
  return listAsync.maybeWhen(
    data: (receipts) {
      for (final receipt in receipts) {
        if (receipt.id == id) return receipt;
      }
      return null;
    },
    orElse: () => ref.read(receiptRepositoryProvider).getById(id),
  );
});
