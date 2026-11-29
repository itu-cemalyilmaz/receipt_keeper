import 'package:flutter_test/flutter_test.dart';
import 'package:receipt_keeper/core/utils/stable_hash.dart';

void main() {
  group('stableNotificationId', () {
    test('returns deterministic value for identical inputs', () {
      const uuid = '550e8400-e29b-41d4-a716-446655440000';
      final first = stableNotificationId(uuid, tierOffset: 7);
      final second = stableNotificationId(uuid, tierOffset: 7);
      expect(first, equals(second));
    });

    test('always returns positive 31-bit integer', () {
      for (var i = 0; i < 500; i++) {
        final id = stableNotificationId('receipt-$i', tierOffset: i % 30);
        expect(id, greaterThan(0));
        expect(id, lessThanOrEqualTo(0x7fffffff));
      }
    });

    test(
      'produces distinct IDs across reminder tiers for the same receipt',
      () {
        const uuid = 'a1b2c3d4-e5f6-4789-9abc-def012345678';
        final id30 = stableNotificationId(uuid, tierOffset: 30);
        final id7 = stableNotificationId(uuid, tierOffset: 7);
        final id1 = stableNotificationId(uuid, tierOffset: 1);

        expect({id30, id7, id1}.length, 3);
      },
    );

    test('maintains zero collisions across 1000 distinct receipt IDs', () {
      final ids = <int>{};
      for (var i = 0; i < 1000; i++) {
        ids.add(stableNotificationId('receipt-uuid-$i', tierOffset: 7));
      }
      expect(ids.length, 1000);
    });
  });
}
