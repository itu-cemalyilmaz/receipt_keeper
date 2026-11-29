import 'package:meta/meta.dart';

import '../entities/receipt.dart';
import '../entities/receipt_category.dart';
import '../entities/warranty_status.dart';

enum ReceiptStatusFilter { all, active, expiringSoon, expired }

enum ReceiptSortField { expiryDateAsc, purchaseDateDesc, amountDesc, titleAsc }

@immutable
class ReceiptFilterState {
  const ReceiptFilterState({
    this.query = '',
    this.statusFilter = ReceiptStatusFilter.all,
    this.categoryFilter,
    this.sortField = ReceiptSortField.expiryDateAsc,
  });

  final String query;
  final ReceiptStatusFilter statusFilter;
  final ReceiptCategory? categoryFilter;
  final ReceiptSortField sortField;

  bool get hasActiveFilters =>
      query.trim().isNotEmpty ||
      statusFilter != ReceiptStatusFilter.all ||
      categoryFilter != null;

  ReceiptFilterState copyWith({
    String? query,
    ReceiptStatusFilter? statusFilter,
    ReceiptCategory? categoryFilter,
    bool clearCategoryFilter = false,
    ReceiptSortField? sortField,
  }) {
    return ReceiptFilterState(
      query: query ?? this.query,
      statusFilter: statusFilter ?? this.statusFilter,
      categoryFilter: clearCategoryFilter
          ? null
          : (categoryFilter ?? this.categoryFilter),
      sortField: sortField ?? this.sortField,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ReceiptFilterState &&
          query == other.query &&
          statusFilter == other.statusFilter &&
          categoryFilter == other.categoryFilter &&
          sortField == other.sortField;

  @override
  int get hashCode =>
      Object.hash(query, statusFilter, categoryFilter, sortField);
}

@immutable
class ReceiptSummary {
  const ReceiptSummary({
    required this.totalCount,
    required this.activeCount,
    required this.expiringSoonCount,
    required this.expiredCount,
    required this.protectedValueByCurrency,
  });

  final int totalCount;
  final int activeCount;
  final int expiringSoonCount;
  final int expiredCount;

  /// Sum of purchase amounts for non-expired warranties grouped by currency.
  final Map<String, double> protectedValueByCurrency;
}

/// Pure-Dart search, filtering, sorting, and portfolio summary engine.
abstract final class ReceiptQueryEngine {
  /// Normalizes strings for Turkish-aware, accent-tolerant case-insensitive
  /// substring matching.
  static String normalizeSearchText(String input) {
    return input
        .replaceAll('İ', 'i')
        .replaceAll('I', 'i')
        .replaceAll('ı', 'i')
        .replaceAll('Ğ', 'g')
        .replaceAll('ğ', 'g')
        .replaceAll('Ü', 'u')
        .replaceAll('ü', 'u')
        .replaceAll('Ş', 's')
        .replaceAll('ş', 's')
        .replaceAll('Ö', 'o')
        .replaceAll('ö', 'o')
        .replaceAll('Ç', 'c')
        .replaceAll('ç', 'c')
        .toLowerCase()
        .trim();
  }

  /// Applies full-text query, status/category filters, and deterministic sort.
  static List<Receipt> apply(
    List<Receipt> receipts,
    ReceiptFilterState filter, {
    DateTime? referenceDate,
  }) {
    final normalizedQuery = normalizeSearchText(filter.query);

    final filtered = receipts.where((receipt) {
      if (filter.categoryFilter != null &&
          receipt.category != filter.categoryFilter) {
        return false;
      }

      if (filter.statusFilter != ReceiptStatusFilter.all) {
        final status = receipt.warrantyStatus(referenceDate: referenceDate);
        final matchesStatus = switch (filter.statusFilter) {
          ReceiptStatusFilter.all => true,
          ReceiptStatusFilter.active => status.state == WarrantyState.active,
          ReceiptStatusFilter.expiringSoon =>
            status.state == WarrantyState.expiringSoon,
          ReceiptStatusFilter.expired => status.state == WarrantyState.expired,
        };
        if (!matchesStatus) return false;
      }

      if (normalizedQuery.isNotEmpty) {
        final searchableFields = [
          receipt.title,
          receipt.storeName ?? '',
          receipt.notes ?? '',
          receipt.serialNumber ?? '',
          receipt.extractedOcrText ?? '',
        ];
        final matchesQuery = searchableFields.any(
          (field) => normalizeSearchText(field).contains(normalizedQuery),
        );
        if (!matchesQuery) return false;
      }

      return true;
    }).toList();

    filtered.sort((a, b) {
      final primary = switch (filter.sortField) {
        ReceiptSortField.expiryDateAsc => a.expiryDate.compareTo(b.expiryDate),
        ReceiptSortField.purchaseDateDesc => b.purchaseDate.compareTo(
          a.purchaseDate,
        ),
        ReceiptSortField.amountDesc => (b.amount ?? -1).compareTo(
          a.amount ?? -1,
        ),
        ReceiptSortField.titleAsc => normalizeSearchText(
          a.title,
        ).compareTo(normalizeSearchText(b.title)),
      };
      if (primary != 0) return primary;
      return a.id.compareTo(b.id);
    });

    return filtered;
  }

  /// Computes warranty counts and active protected value totals per currency.
  static ReceiptSummary summarize(
    List<Receipt> receipts, {
    DateTime? referenceDate,
  }) {
    var activeCount = 0;
    var expiringSoonCount = 0;
    var expiredCount = 0;
    final protectedByCurrency = <String, double>{};

    for (final receipt in receipts) {
      final status = receipt.warrantyStatus(referenceDate: referenceDate);
      switch (status.state) {
        case WarrantyState.active:
          activeCount++;
        case WarrantyState.expiringSoon:
          expiringSoonCount++;
        case WarrantyState.expired:
          expiredCount++;
      }

      if (!status.isExpired && receipt.amount != null && receipt.amount! > 0) {
        protectedByCurrency.update(
          receipt.currency,
          (value) => value + receipt.amount!,
          ifAbsent: () => receipt.amount!,
        );
      }
    }

    return ReceiptSummary(
      totalCount: receipts.length,
      activeCount: activeCount,
      expiringSoonCount: expiringSoonCount,
      expiredCount: expiredCount,
      protectedValueByCurrency: Map.unmodifiable(protectedByCurrency),
    );
  }
}
