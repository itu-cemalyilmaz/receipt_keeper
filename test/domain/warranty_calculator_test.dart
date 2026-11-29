import 'package:flutter_test/flutter_test.dart';
import 'package:receipt_keeper/domain/entities/warranty_status.dart';
import 'package:receipt_keeper/domain/services/warranty_calculator.dart';

void main() {
  group('WarrantyCalculator.addMonths', () {
    test('clamps Jan 31 + 1 month to Feb 28 on non-leap years', () {
      final result = WarrantyCalculator.addMonths(DateTime(2025, 1, 31), 1);
      expect(result, DateTime(2025, 2, 28));
    });

    test('clamps Jan 31 + 1 month to Feb 29 on leap years', () {
      final result = WarrantyCalculator.addMonths(DateTime(2024, 1, 31), 1);
      expect(result, DateTime(2024, 2, 29));
    });

    test('clamps Feb 29 leap-day purchase + 12 months to Feb 28 next year', () {
      final result = WarrantyCalculator.addMonths(DateTime(2024, 2, 29), 12);
      expect(result, DateTime(2025, 2, 28));
    });

    test('preserves Feb 29 when adding 48 months to another leap year', () {
      final result = WarrantyCalculator.addMonths(DateTime(2024, 2, 29), 48);
      expect(result, DateTime(2028, 2, 29));
    });

    test('clamps 31st to 30th for 30-day months', () {
      final result = WarrantyCalculator.addMonths(DateTime(2025, 10, 31), 6);
      expect(result, DateTime(2026, 4, 30));
    });

    test('handles multi-year durations accurately', () {
      final result = WarrantyCalculator.addMonths(DateTime(2023, 6, 15), 60);
      expect(result, DateTime(2028, 6, 15));
    });

    test('supports negative month offsets cleanly across year boundary', () {
      final result = WarrantyCalculator.addMonths(DateTime(2025, 1, 31), -2);
      expect(result, DateTime(2024, 11, 30));
    });
  });

  group('WarrantyCalculator.calendarDaysBetween', () {
    test('is invariant across daylight-saving transition boundaries', () {
      final springDays = WarrantyCalculator.calendarDaysBetween(
        DateTime(2025, 3, 1),
        DateTime(2025, 4, 1),
      );
      final fallDays = WarrantyCalculator.calendarDaysBetween(
        DateTime(2025, 10, 1),
        DateTime(2025, 11, 1),
      );
      expect(springDays, 31);
      expect(fallDays, 31);
    });
  });

  group('WarrantyCalculator.evaluate', () {
    test('marks warranty active when more than threshold days remain', () {
      final status = WarrantyCalculator.evaluate(
        purchaseDate: DateTime(2025, 1, 1),
        warrantyMonths: 12,
        referenceDate: DateTime(2025, 11, 1, 23, 59),
      );

      expect(status.expiryDate, DateTime(2026, 1, 1));
      expect(status.daysRemaining, 61);
      expect(status.state, WarrantyState.active);
      expect(status.isExpired, isFalse);
    });

    test('marks warranty expiringSoon on threshold boundary (30 days)', () {
      final status = WarrantyCalculator.evaluate(
        purchaseDate: DateTime(2025, 1, 1),
        warrantyMonths: 12,
        referenceDate: DateTime(2025, 12, 2),
      );

      expect(status.daysRemaining, 30);
      expect(status.state, WarrantyState.expiringSoon);
    });

    test(
      'treats expiry day itself as valid (0 days remaining, not expired)',
      () {
        final status = WarrantyCalculator.evaluate(
          purchaseDate: DateTime(2025, 1, 15),
          warrantyMonths: 12,
          referenceDate: DateTime(2026, 1, 15, 22, 30),
        );

        expect(status.daysRemaining, 0);
        expect(status.state, WarrantyState.expiringSoon);
        expect(status.isExpired, isFalse);
      },
    );

    test('marks warranty expired one calendar day after expiry date', () {
      final status = WarrantyCalculator.evaluate(
        purchaseDate: DateTime(2025, 1, 15),
        warrantyMonths: 12,
        referenceDate: DateTime(2026, 1, 16, 0, 1),
      );

      expect(status.daysRemaining, -1);
      expect(status.state, WarrantyState.expired);
      expect(status.isExpired, isTrue);
    });
  });
}
