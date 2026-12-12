import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/receipt.dart';
import '../../domain/entities/receipt_category.dart';
import '../../domain/services/receipt_query_engine.dart';
import '../providers/core_providers.dart';

/// Reactive stream of all persisted receipts.
final receiptListStreamProvider = StreamProvider<List<Receipt>>((ref) {
  final repo = ref.watch(receiptRepositoryProvider);
  return repo.watchAll();
});

/// Mutable search, filter, and sort criteria for the receipt list screen.
class ReceiptFilterNotifier extends Notifier<ReceiptFilterState> {
  @override
  ReceiptFilterState build() => const ReceiptFilterState();

  void setQuery(String query) {
    if (state.query == query) return;
    state = state.copyWith(query: query);
  }

  void setStatusFilter(ReceiptStatusFilter statusFilter) {
    if (state.statusFilter == statusFilter) return;
    state = state.copyWith(statusFilter: statusFilter);
  }

  void setCategoryFilter(ReceiptCategory? category) {
    if (state.categoryFilter == category) return;
    state = category == null
        ? state.copyWith(clearCategoryFilter: true)
        : state.copyWith(categoryFilter: category);
  }

  void setSortField(ReceiptSortField sortField) {
    if (state.sortField == sortField) return;
    state = state.copyWith(sortField: sortField);
  }

  void clearFilters() {
    if (!state.hasActiveFilters) return;
    state = state.copyWith(
      query: '',
      statusFilter: ReceiptStatusFilter.all,
      clearCategoryFilter: true,
    );
  }
}

final receiptFilterProvider =
    NotifierProvider<ReceiptFilterNotifier, ReceiptFilterState>(
      ReceiptFilterNotifier.new,
    );

/// Filtered and sorted receipts derived from [receiptListStreamProvider] and
/// [receiptFilterProvider].
final filteredReceiptsProvider = Provider<AsyncValue<List<Receipt>>>((ref) {
  final receiptsAsync = ref.watch(receiptListStreamProvider);
  final filter = ref.watch(receiptFilterProvider);
  return receiptsAsync.whenData(
    (receipts) => ReceiptQueryEngine.apply(receipts, filter),
  );
});

/// High-level portfolio summary computed across all stored receipts.
final receiptSummaryProvider = Provider<ReceiptSummary>((ref) {
  final receipts = ref.watch(receiptListStreamProvider).valueOrNull ?? const [];
  return ReceiptQueryEngine.summarize(receipts);
});

/// Reactive lookup for a single receipt by ID, using `select` so unrelated
/// receipt mutations do not trigger unnecessary detail-page rebuilds.
final receiptByIdProvider = Provider.family<Receipt?, String>((ref, id) {
  return ref.watch(
    receiptListStreamProvider.select(
      (listAsync) => listAsync.maybeWhen(
        data: (receipts) {
          for (final receipt in receipts) {
            if (receipt.id == id) return receipt;
          }
          return null;
        },
        orElse: () => ref.read(receiptRepositoryProvider).getById(id),
      ),
    ),
  );
});
