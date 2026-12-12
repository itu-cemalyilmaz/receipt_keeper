import 'package:meta/meta.dart';

import '../entities/receipt.dart';
import '../entities/receipt_category.dart';
import '../entities/warranty_status.dart';
import 'warranty_calculator.dart';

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
  /// Single-pass Turkish-aware, accent-tolerant ASCII-folding normalizer.
  ///
  /// Avoids chained `.replaceAll()` intermediate string allocations in hot
  /// search and sort loops.
  static String normalizeSearchText(String input) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) return '';

    final length = trimmed.length;
    final buffer = StringBuffer();
    for (var i = 0; i < length; i++) {
      final code = trimmed.codeUnitAt(i);
      switch (code) {
        case 0x49: // 'I'
        case 0x0130: // 'İ'
        case 0x0131: // 'ı'
          buffer.writeCharCode(0x69); // 'i'
        case 0x011E: // 'Ğ'
        case 0x011F: // 'ğ'
          buffer.writeCharCode(0x67); // 'g'
        case 0x00DC: // 'Ü'
        case 0x00FC: // 'ü'
          buffer.writeCharCode(0x75); // 'u'
        case 0x015E: // 'Ş'
        case 0x015F: // 'ş'
          buffer.writeCharCode(0x73); // 's'
        case 0x00D6: // 'Ö'
        case 0x00F6: // 'ö'
          buffer.writeCharCode(0x6F); // 'o'
        case 0x00C7: // 'Ç'
        case 0x00E7: // 'ç'
          buffer.writeCharCode(0x63); // 'c'
        default:
          if (code >= 0x41 && code <= 0x5A) {
            buffer.writeCharCode(code + 32);
          } else {
            buffer.writeCharCode(code);
          }
      }
    }
    return buffer.toString();
  }

  static bool _matchesField(String? field, String normalizedQuery) {
    if (field == null || field.isEmpty) return false;
    return normalizeSearchText(field).contains(normalizedQuery);
  }

  /// Applies full-text query, status/category filters, and deterministic sort.
  static List<Receipt> apply(
    List<Receipt> receipts,
    ReceiptFilterState filter, {
    DateTime? referenceDate,
  }) {
    if (receipts.isEmpty) return const [];

    final normalizedQuery = normalizeSearchText(filter.query);
    final today = WarrantyCalculator.dateOnly(referenceDate ?? DateTime.now());

    final filtered = <Receipt>[];
    for (final receipt in receipts) {
      if (filter.categoryFilter != null &&
          receipt.category != filter.categoryFilter) {
        continue;
      }

      if (filter.statusFilter != ReceiptStatusFilter.all) {
        final status = receipt.warrantyStatus(referenceDate: today);
        final matchesStatus = switch (filter.statusFilter) {
          ReceiptStatusFilter.all => true,
          ReceiptStatusFilter.active => status.state == WarrantyState.active,
          ReceiptStatusFilter.expiringSoon =>
            status.state == WarrantyState.expiringSoon,
          ReceiptStatusFilter.expired => status.state == WarrantyState.expired,
        };
        if (!matchesStatus) continue;
      }

      if (normalizedQuery.isNotEmpty) {
        final matches =
            _matchesField(receipt.title, normalizedQuery) ||
            _matchesField(receipt.storeName, normalizedQuery) ||
            _matchesField(receipt.notes, normalizedQuery) ||
            _matchesField(receipt.serialNumber, normalizedQuery) ||
            _matchesField(receipt.extractedOcrText, normalizedQuery);
        if (!matches) continue;
      }

      filtered.add(receipt);
    }

    if (filtered.length <= 1) return filtered;

    if (filter.sortField == ReceiptSortField.titleAsc) {
      // Precompute normalized sort keys once (O(N)) instead of O(N log N).
      final sortKeys = <String, String>{
        for (final r in filtered) r.id: normalizeSearchText(r.title),
      };
      filtered.sort((a, b) {
        final primary = sortKeys[a.id]!.compareTo(sortKeys[b.id]!);
        return primary != 0 ? primary : a.id.compareTo(b.id);
      });
      return filtered;
    }

    filtered.sort((a, b) {
      final primary = switch (filter.sortField) {
        ReceiptSortField.expiryDateAsc => a.expiryDate.compareTo(b.expiryDate),
        ReceiptSortField.purchaseDateDesc => b.purchaseDate.compareTo(
          a.purchaseDate,
        ),
        ReceiptSortField.amountDesc => (b.amount ?? -1).compareTo(
          a.amount ?? -1,
        ),
        ReceiptSortField.titleAsc => 0,
      };
      return primary != 0 ? primary : a.id.compareTo(b.id);
    });

    return filtered;
  }

  /// Computes warranty counts and active protected value totals per currency.
  static ReceiptSummary summarize(
    List<Receipt> receipts, {
    DateTime? referenceDate,
  }) {
    final today = WarrantyCalculator.dateOnly(referenceDate ?? DateTime.now());
    var activeCount = 0;
    var expiringSoonCount = 0;
    var expiredCount = 0;
    final protectedByCurrency = <String, double>{};

    for (final receipt in receipts) {
      final status = receipt.warrantyStatus(referenceDate: today);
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
