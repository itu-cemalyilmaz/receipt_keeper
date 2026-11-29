import 'package:flutter_test/flutter_test.dart';
import 'package:receipt_keeper/domain/entities/app_settings.dart';
import 'package:receipt_keeper/domain/entities/ocr_document.dart';
import 'package:receipt_keeper/domain/entities/receipt.dart';
import 'package:receipt_keeper/domain/entities/receipt_category.dart';
import 'package:receipt_keeper/domain/entities/warranty_status.dart';

void main() {
  group('Receipt entity', () {
    test(
      'supports value equality, hashCode, and nullable field clearing via copyWith',
      () {
        final base = Receipt(
          id: 'r-1',
          title: 'Laptop',
          purchaseDate: DateTime(2025, 3, 15, 14, 30),
          warrantyMonths: 24,
          imagePath: '/img/1.jpg',
          notes: 'Note',
          storeName: 'Teknosa',
          category: ReceiptCategory.electronics,
          amount: 35000.0,
          currency: 'TRY',
          serialNumber: 'SN-1',
          extractedOcrText: 'RAW OCR',
          createdAt: DateTime(2025, 3, 15),
          updatedAt: DateTime(2025, 3, 15),
        );
        final clone = base.copyWith();

        expect(base, equals(clone));
        expect(base.hashCode, equals(clone.hashCode));
        expect(base.purchaseDate, DateTime(2025, 3, 15));

        final cleared = base.copyWith(
          clearImagePath: true,
          clearNotes: true,
          clearStoreName: true,
          clearAmount: true,
          clearSerialNumber: true,
          clearExtractedOcrText: true,
        );
        expect(cleared.imagePath, isNull);
        expect(cleared.notes, isNull);
        expect(cleared.storeName, isNull);
        expect(cleared.amount, isNull);
        expect(cleared.serialNumber, isNull);
        expect(cleared.extractedOcrText, isNull);
      },
    );
  });

  group('ReceiptCategory', () {
    test(
      'round-trips every storage key and falls back to other on unknown values',
      () {
        for (final category in ReceiptCategory.values) {
          expect(ReceiptCategory.fromStorageKey(category.storageKey), category);
        }
        expect(ReceiptCategory.fromStorageKey(null), ReceiptCategory.other);
        expect(
          ReceiptCategory.fromStorageKey('unknown_key'),
          ReceiptCategory.other,
        );
      },
    );
  });

  group('AppSettings & WarrantyStatus', () {
    test('AppSettings implements deep list equality and clearLocaleCode', () {
      const a = AppSettings(
        themePreference: AppThemePreference.dark,
        localeCode: 'tr',
        reminderLeadDays: [30, 7],
      );
      const b = AppSettings(
        themePreference: AppThemePreference.dark,
        localeCode: 'tr',
        reminderLeadDays: [30, 7],
      );
      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));

      final cleared = a.copyWith(clearLocaleCode: true);
      expect(cleared.localeCode, isNull);
      expect(cleared == a, isFalse);
    });

    test('WarrantyStatus exposes accurate state convenience getters', () {
      final active = WarrantyStatus(
        expiryDate: DateTime(2027, 1, 1),
        daysRemaining: 120,
        state: WarrantyState.active,
      );
      expect(active.isActive, isTrue);
      expect(active.isExpiringSoon, isFalse);
      expect(active.isExpired, isFalse);
    });
  });

  group('OcrBoundingBox geometry', () {
    test(
      'computes dimensions, centroids, and vertical overlap ratios accurately',
      () {
        const a = OcrBoundingBox(left: 10, top: 100, right: 110, bottom: 120);
        const sameRow = OcrBoundingBox(
          left: 200,
          top: 104,
          right: 300,
          bottom: 124,
        );
        const nextRow = OcrBoundingBox(
          left: 10,
          top: 130,
          right: 110,
          bottom: 150,
        );

        expect(a.width, 100);
        expect(a.height, 20);
        expect(a.centerX, 60);
        expect(a.centerY, 110);
        expect(a.verticalOverlapRatio(sameRow), closeTo(0.8, 0.001));
        expect(a.verticalOverlapRatio(nextRow), 0.0);
      },
    );
  });
}
