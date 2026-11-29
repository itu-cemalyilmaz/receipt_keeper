import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:receipt_keeper/app.dart';
import 'package:receipt_keeper/application/providers/core_providers.dart';
import 'package:receipt_keeper/domain/entities/receipt.dart';
import 'package:receipt_keeper/domain/repositories/notification_scheduler.dart';
import 'package:receipt_keeper/domain/repositories/receipt_repository.dart';

class _InMemoryReceiptRepository implements ReceiptRepository {
  final Map<String, Receipt> _store = {};
  final StreamController<List<Receipt>> _controller =
      StreamController<List<Receipt>>.broadcast();

  @override
  List<Receipt> getAll() {
    final list = _store.values.toList()
      ..sort((a, b) => a.expiryDate.compareTo(b.expiryDate));
    return list;
  }

  @override
  Receipt? getById(String id) => _store[id];

  @override
  Stream<List<Receipt>> watchAll() async* {
    yield getAll();
    yield* _controller.stream;
  }

  @override
  Future<void> save(Receipt receipt) async {
    _store[receipt.id] = receipt;
    _controller.add(getAll());
  }

  @override
  Future<void> delete(String id) async {
    _store.remove(id);
    _controller.add(getAll());
  }

  Future<void> dispose() => _controller.close();
}

class _MockNotificationScheduler extends Mock
    implements NotificationScheduler {}

void main() {
  testWidgets('ReceiptListPage reacts to repository additions', (tester) async {
    final repo = _InMemoryReceiptRepository();
    final scheduler = _MockNotificationScheduler();

    addTearDown(repo.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          receiptRepositoryProvider.overrideWithValue(repo),
          notificationSchedulerProvider.overrideWithValue(scheduler),
        ],
        child: const ReceiptKeeperApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('My Receipts'), findsOneWidget);
    expect(find.textContaining('No receipts yet'), findsOneWidget);

    await repo.save(
      Receipt(
        id: 'test-1',
        title: 'Mechanical Keyboard',
        purchaseDate: DateTime.now().subtract(const Duration(days: 10)),
        warrantyMonths: 24,
        notes: 'Bought online',
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Mechanical Keyboard'), findsOneWidget);

    await tester.tap(find.text('Mechanical Keyboard'));
    await tester.pumpAndSettle();

    expect(find.text('Bought online'), findsOneWidget);
    expect(find.text('24 months'), findsOneWidget);
  });

  testWidgets('AddReceiptPage validates missing title and date', (
    tester,
  ) async {
    final repo = _InMemoryReceiptRepository();
    final scheduler = _MockNotificationScheduler();

    addTearDown(repo.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          receiptRepositoryProvider.overrideWithValue(repo),
          notificationSchedulerProvider.overrideWithValue(scheduler),
        ],
        child: const ReceiptKeeperApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();

    expect(find.text('New Receipt'), findsOneWidget);

    await tester.tap(find.text('Save Receipt'));
    await tester.pumpAndSettle();

    expect(find.text('Product name is required'), findsOneWidget);
    expect(find.text('Please select a purchase date'), findsOneWidget);
  });
}
