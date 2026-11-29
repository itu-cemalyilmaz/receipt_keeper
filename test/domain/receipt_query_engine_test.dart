import 'package:flutter_test/flutter_test.dart';
import 'package:receipt_keeper/domain/entities/receipt.dart';
import 'package:receipt_keeper/domain/entities/receipt_category.dart';
import 'package:receipt_keeper/domain/services/receipt_query_engine.dart';

void main() {
  final refDate = DateTime(2026, 6, 1);

  final sampleReceipts = [
    Receipt(
      id: '1',
      title: 'İPhone 16 Pro',
      storeName: 'Teknosa İstanbul',
      category: ReceiptCategory.electronics,
      purchaseDate: DateTime(2025, 6, 15),
      warrantyMonths: 24, // expires 2027-06-15 -> active
      amount: 64999.50,
      currency: 'TRY',
      serialNumber: 'SN-IPH-9981',
      extractedOcrText: 'TEKNOSA FATURA KDV DAHIL 64999,50',
    ),
    Receipt(
      id: '2',
      title: 'Çamaşır Makinesi',
      storeName: 'Arçelik',
      category: ReceiptCategory.appliances,
      purchaseDate: DateTime(2024, 6, 15),
      warrantyMonths: 24, // expires 2026-06-15 -> expiringSoon (14 days)
      amount: 22500.00,
      currency: 'TRY',
      notes: 'Yetkili servis kurulumu yapıldı',
    ),
    Receipt(
      id: '3',
      title: 'Running Shoes',
      storeName: 'Decathlon',
      category: ReceiptCategory.clothing,
      purchaseDate: DateTime(2024, 1, 10),
      warrantyMonths: 12, // expires 2025-01-10 -> expired
      amount: 89.99,
      currency: 'EUR',
    ),
    Receipt(
      id: '4',
      title: 'Ergonomic Desk Chair',
      storeName: 'IKEA',
      category: ReceiptCategory.furniture,
      purchaseDate: DateTime(2025, 10, 1),
      warrantyMonths: 36, // expires 2028-10-01 -> active
      amount: 320.00,
      currency: 'USD',
    ),
  ];

  group('ReceiptQueryEngine.apply', () {
    test(
      'supports Turkish case-insensitive search across title, store, notes, serial, and OCR text',
      () {
        // Turkish İ/ı/ş/ç normalization
        final byStore = ReceiptQueryEngine.apply(
          sampleReceipts,
          const ReceiptFilterState(query: 'istanbul'),
          referenceDate: refDate,
        );
        expect(byStore.map((r) => r.id), ['1']);

        final byTurkishChars = ReceiptQueryEngine.apply(
          sampleReceipts,
          const ReceiptFilterState(query: 'camasir'),
          referenceDate: refDate,
        );
        expect(byTurkishChars.map((r) => r.id), ['2']);

        final bySerial = ReceiptQueryEngine.apply(
          sampleReceipts,
          const ReceiptFilterState(query: 'sn-iph-9981'),
          referenceDate: refDate,
        );
        expect(bySerial.map((r) => r.id), ['1']);

        final byOcr = ReceiptQueryEngine.apply(
          sampleReceipts,
          const ReceiptFilterState(query: 'kdv dahil'),
          referenceDate: refDate,
        );
        expect(byOcr.map((r) => r.id), ['1']);
      },
    );

    test('filters by warranty status and category', () {
      final expiring = ReceiptQueryEngine.apply(
        sampleReceipts,
        const ReceiptFilterState(
          statusFilter: ReceiptStatusFilter.expiringSoon,
        ),
        referenceDate: refDate,
      );
      expect(expiring.map((r) => r.id), ['2']);

      final expired = ReceiptQueryEngine.apply(
        sampleReceipts,
        const ReceiptFilterState(statusFilter: ReceiptStatusFilter.expired),
        referenceDate: refDate,
      );
      expect(expired.map((r) => r.id), ['3']);

      final electronics = ReceiptQueryEngine.apply(
        sampleReceipts,
        const ReceiptFilterState(categoryFilter: ReceiptCategory.electronics),
        referenceDate: refDate,
      );
      expect(electronics.map((r) => r.id), ['1']);
    });

    test('sorts accurately across all sort modes', () {
      final byExpiry = ReceiptQueryEngine.apply(
        sampleReceipts,
        const ReceiptFilterState(sortField: ReceiptSortField.expiryDateAsc),
        referenceDate: refDate,
      );
      expect(byExpiry.map((r) => r.id), ['3', '2', '1', '4']);

      final byPurchaseDesc = ReceiptQueryEngine.apply(
        sampleReceipts,
        const ReceiptFilterState(sortField: ReceiptSortField.purchaseDateDesc),
        referenceDate: refDate,
      );
      expect(byPurchaseDesc.map((r) => r.id), ['4', '1', '2', '3']);

      final byAmountDesc = ReceiptQueryEngine.apply(
        sampleReceipts,
        const ReceiptFilterState(sortField: ReceiptSortField.amountDesc),
        referenceDate: refDate,
      );
      expect(byAmountDesc.map((r) => r.id), ['1', '2', '4', '3']);

      final byTitle = ReceiptQueryEngine.apply(
        sampleReceipts,
        const ReceiptFilterState(sortField: ReceiptSortField.titleAsc),
        referenceDate: refDate,
      );
      expect(byTitle.map((r) => r.id), ['2', '4', '1', '3']);
    });
  });

  group('ReceiptQueryEngine.summarize', () {
    test(
      'counts statuses and sums protected value excluding expired items',
      () {
        final summary = ReceiptQueryEngine.summarize(
          sampleReceipts,
          referenceDate: refDate,
        );

        expect(summary.totalCount, 4);
        expect(summary.activeCount, 2);
        expect(summary.expiringSoonCount, 1);
        expect(summary.expiredCount, 1);
        expect(
          summary.protectedValueByCurrency['TRY'],
          closeTo(87499.50, 0.001),
        );
        expect(summary.protectedValueByCurrency['USD'], closeTo(320.00, 0.001));
        // Expired EUR receipt must NOT be included in active protected value.
        expect(summary.protectedValueByCurrency.containsKey('EUR'), isFalse);
      },
    );
  });
}
