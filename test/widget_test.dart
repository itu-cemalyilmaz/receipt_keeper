import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:receipt_keeper/app.dart';
import 'package:receipt_keeper/application/providers/core_providers.dart';
import 'package:receipt_keeper/core/router/app_router.dart';
import 'package:receipt_keeper/domain/entities/app_settings.dart';
import 'package:receipt_keeper/domain/entities/receipt.dart';
import 'package:receipt_keeper/domain/entities/receipt_category.dart';
import 'package:receipt_keeper/domain/repositories/image_storage.dart';
import 'package:receipt_keeper/domain/repositories/notification_scheduler.dart';
import 'package:receipt_keeper/domain/repositories/receipt_repository.dart';
import 'package:receipt_keeper/domain/repositories/settings_repository.dart';
import 'package:receipt_keeper/presentation/widgets/receipt_image_view.dart';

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

class _InMemorySettingsRepository implements SettingsRepository {
  _InMemorySettingsRepository([AppSettings? initial])
    : _settings = initial ?? const AppSettings(localeCode: 'en');

  AppSettings _settings;

  @override
  AppSettings load() => _settings;

  @override
  Future<void> save(AppSettings settings) async {
    _settings = settings;
  }
}

class _MockNotificationScheduler extends Mock
    implements NotificationScheduler {}

class _MockImageStorage extends Mock implements ImageStorage {}

_MockNotificationScheduler _buildScheduler({
  Stream<String>? taps,
  String? initialReceiptId,
}) {
  final scheduler = _MockNotificationScheduler();
  when(
    () => scheduler.notificationTaps,
  ).thenAnswer((_) => taps ?? const Stream<String>.empty());
  when(
    () => scheduler.getInitialNotificationReceiptId(),
  ).thenAnswer((_) async => initialReceiptId);
  when(
    () => scheduler.scheduleExpiryReminders(
      any(),
      leadDays: any(named: 'leadDays'),
    ),
  ).thenAnswer((_) async {});
  when(
    () => scheduler.cancelReminders(any(), leadDays: any(named: 'leadDays')),
  ).thenAnswer((_) async {});
  return scheduler;
}

Widget _buildTestApp({
  required ReceiptRepository repo,
  required SettingsRepository settingsRepo,
  required NotificationScheduler scheduler,
  required ImageStorage imageStorage,
  bool showSplashOnLaunch = false,
}) {
  return ProviderScope(
    overrides: [
      receiptRepositoryProvider.overrideWithValue(repo),
      settingsRepositoryProvider.overrideWithValue(settingsRepo),
      notificationSchedulerProvider.overrideWithValue(scheduler),
      imageStorageProvider.overrideWithValue(imageStorage),
      if (showSplashOnLaunch)
        showSplashOnLaunchProvider.overrideWithValue(true),
    ],
    child: const ReceiptKeeperApp(),
  );
}

void main() {
  setUpAll(() {
    registerFallbackValue(
      Receipt(
        id: 'fallback',
        title: 'Fallback',
        purchaseDate: DateTime(2025, 1, 1),
        warrantyMonths: 12,
      ),
    );
  });

  testWidgets(
    'Receipt list reacts to additions, supports detail view & delete',
    (tester) async {
      final repo = _InMemoryReceiptRepository();
      final settingsRepo = _InMemorySettingsRepository();
      final scheduler = _buildScheduler();
      final imageStorage = _MockImageStorage();

      when(() => imageStorage.deleteImage(any())).thenAnswer((_) async {});
      addTearDown(repo.dispose);

      await tester.pumpWidget(
        _buildTestApp(
          repo: repo,
          settingsRepo: settingsRepo,
          scheduler: scheduler,
          imageStorage: imageStorage,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('My Receipts'), findsOneWidget);
      expect(find.textContaining('No receipts yet'), findsOneWidget);

      await repo.save(
        Receipt(
          id: 'test-1',
          title: 'Mechanical Keyboard',
          storeName: 'Amazon TR',
          category: ReceiptCategory.electronics,
          purchaseDate: DateTime.now().subtract(const Duration(days: 10)),
          warrantyMonths: 24,
          amount: 3499.0,
          currency: 'TRY',
          notes: 'Bought online',
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Mechanical Keyboard'), findsOneWidget);

      await tester.tap(find.text('Mechanical Keyboard'));
      await tester.pumpAndSettle();

      expect(find.text('Bought online'), findsOneWidget);
      expect(find.text('24 months'), findsOneWidget);
      expect(find.text('Amazon TR'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.delete_outline));
      await tester.pumpAndSettle();
      expect(find.text('Delete receipt?'), findsOneWidget);

      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();

      expect(find.textContaining('No receipts yet'), findsOneWidget);
      verify(() => scheduler.cancelReminders('test-1')).called(1);
    },
  );

  testWidgets('ReceiptFormPage validates missing title and date', (
    tester,
  ) async {
    final repo = _InMemoryReceiptRepository();
    final settingsRepo = _InMemorySettingsRepository();
    final scheduler = _buildScheduler();
    final imageStorage = _MockImageStorage();
    addTearDown(repo.dispose);

    await tester.pumpWidget(
      _buildTestApp(
        repo: repo,
        settingsRepo: settingsRepo,
        scheduler: scheduler,
        imageStorage: imageStorage,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();

    expect(find.text('New Receipt'), findsOneWidget);

    final formScrollable = find
        .descendant(of: find.byType(Form), matching: find.byType(Scrollable))
        .first;
    await tester.scrollUntilVisible(
      find.text('Save Receipt'),
      300,
      scrollable: formScrollable,
    );
    await tester.ensureVisible(find.text('Save Receipt'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save Receipt'));
    await tester.pumpAndSettle();

    await tester.drag(formScrollable, const Offset(0, 600));
    await tester.pumpAndSettle();
    expect(find.text('Product name is required'), findsOneWidget);
    expect(find.text('Please select a purchase date'), findsOneWidget);
  });

  testWidgets('Receipt list search bar and status chips filter items live', (
    tester,
  ) async {
    final repo = _InMemoryReceiptRepository();
    final settingsRepo = _InMemorySettingsRepository();
    final scheduler = _buildScheduler();
    final imageStorage = _MockImageStorage();
    addTearDown(repo.dispose);

    await repo.save(
      Receipt(
        id: 'active-1',
        title: 'MacBook Pro',
        storeName: 'Apple',
        purchaseDate: DateTime.now().subtract(const Duration(days: 5)),
        warrantyMonths: 24,
      ),
    );
    await repo.save(
      Receipt(
        id: 'expired-1',
        title: 'Old Router',
        storeName: 'Teknosa',
        purchaseDate: DateTime(2020, 1, 1),
        warrantyMonths: 12,
      ),
    );

    await tester.pumpWidget(
      _buildTestApp(
        repo: repo,
        settingsRepo: settingsRepo,
        scheduler: scheduler,
        imageStorage: imageStorage,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('MacBook Pro'), findsOneWidget);
    expect(find.text('Old Router'), findsOneWidget);

    // Filter by status chip 'Expired'.
    await tester.tap(find.widgetWithText(FilterChip, 'Expired'));
    await tester.pumpAndSettle();
    expect(find.text('Old Router'), findsOneWidget);
    expect(find.text('MacBook Pro'), findsNothing);

    // Switch back to 'All' and search via debounced text field.
    await tester.tap(find.widgetWithText(FilterChip, 'All'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'apple');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    expect(find.text('MacBook Pro'), findsOneWidget);
    expect(find.text('Old Router'), findsNothing);
  });

  testWidgets('Edit flow hydrates existing receipt and saves updated title', (
    tester,
  ) async {
    final repo = _InMemoryReceiptRepository();
    final settingsRepo = _InMemorySettingsRepository();
    final scheduler = _buildScheduler();
    final imageStorage = _MockImageStorage();
    addTearDown(repo.dispose);

    await repo.save(
      Receipt(
        id: 'edit-1',
        title: 'Standing Desk',
        storeName: 'IKEA',
        purchaseDate: DateTime(2025, 5, 1),
        warrantyMonths: 24,
      ),
    );

    await tester.pumpWidget(
      _buildTestApp(
        repo: repo,
        settingsRepo: settingsRepo,
        scheduler: scheduler,
        imageStorage: imageStorage,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Standing Desk'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.edit_outlined));
    await tester.pumpAndSettle();

    expect(find.text('Edit Receipt'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Standing Desk'),
      'Standing Desk Pro',
    );

    final formScrollable = find
        .descendant(of: find.byType(Form), matching: find.byType(Scrollable))
        .first;
    await tester.drag(formScrollable, const Offset(0, -600));
    await tester.pumpAndSettle();
    await tester.drag(formScrollable, const Offset(0, -600));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Update Receipt'));
    await tester.pumpAndSettle();

    expect(repo.getById('edit-1')?.title, 'Standing Desk Pro');
  });

  testWidgets(
    'SettingsPage switches language, theme, and runs orphan photo cleanup',
    (tester) async {
      final repo = _InMemoryReceiptRepository();
      final settingsRepo = _InMemorySettingsRepository();
      final scheduler = _buildScheduler();
      final imageStorage = _MockImageStorage();
      when(
        () => imageStorage.purgeOrphanedImages(any()),
      ).thenAnswer((_) async => 3);
      addTearDown(repo.dispose);

      await tester.pumpWidget(
        _buildTestApp(
          repo: repo,
          settingsRepo: settingsRepo,
          scheduler: scheduler,
          imageStorage: imageStorage,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.settings_outlined));
      await tester.pumpAndSettle();

      expect(find.text('Settings'), findsOneWidget);
      expect(find.text('Backup & Data Integrity'), findsOneWidget);

      await tester.tap(find.text('Dark'));
      await tester.pumpAndSettle();
      expect(settingsRepo.load().themePreference, AppThemePreference.dark);

      final settingsScroll = find.byType(Scrollable).last;
      await tester.drag(settingsScroll, const Offset(0, -350));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Clean up unused photos'));
      await tester.pumpAndSettle();
      expect(find.text('Removed 3 unused photo file(s).'), findsOneWidget);

      await tester.drag(settingsScroll, const Offset(0, 350));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Türkçe'));
      await tester.pumpAndSettle();
      expect(find.text('Ayarlar'), findsOneWidget);
      expect(settingsRepo.load().localeCode, 'tr');
    },
  );

  testWidgets('Notification tap deep-links directly to receipt detail page', (
    tester,
  ) async {
    final repo = _InMemoryReceiptRepository();
    await repo.save(
      Receipt(
        id: 'deep-42',
        title: 'OLED Monitor',
        storeName: 'Vatan',
        purchaseDate: DateTime(2025, 4, 10),
        warrantyMonths: 36,
      ),
    );

    final tapController = StreamController<String>.broadcast();
    final settingsRepo = _InMemorySettingsRepository();
    final scheduler = _buildScheduler(taps: tapController.stream);
    final imageStorage = _MockImageStorage();

    addTearDown(() async {
      await tapController.close();
      await repo.dispose();
    });

    await tester.pumpWidget(
      _buildTestApp(
        repo: repo,
        settingsRepo: settingsRepo,
        scheduler: scheduler,
        imageStorage: imageStorage,
      ),
    );
    await tester.pumpAndSettle();

    tapController.add('deep-42');
    await tester.pumpAndSettle();

    expect(find.text('OLED Monitor'), findsOneWidget);
    expect(find.text('36 months'), findsOneWidget);
    expect(find.text('Vatan'), findsOneWidget);
  });

  testWidgets(
    'ReceiptImageView renders graceful placeholder when image file is missing',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: ReceiptImageView(
              imagePath: '/nonexistent/missing_receipt.jpg',
            ),
          ),
        ),
      );

      expect(find.byIcon(Icons.broken_image_outlined), findsOneWidget);
      expect(find.text('Receipt image unavailable'), findsOneWidget);
    },
  );

  testWidgets(
    'Branded SplashPage renders intro and transitions to My Receipts',
    (tester) async {
      final repo = _InMemoryReceiptRepository();
      final settingsRepo = _InMemorySettingsRepository();
      final scheduler = _buildScheduler();
      final imageStorage = _MockImageStorage();

      addTearDown(repo.dispose);

      await tester.pumpWidget(
        _buildTestApp(
          repo: repo,
          settingsRepo: settingsRepo,
          scheduler: scheduler,
          imageStorage: imageStorage,
          showSplashOnLaunch: true,
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Receipt Keeper'), findsOneWidget);
      expect(find.text('100% On-Device · Zero Cloud'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 900));
      await tester.pumpAndSettle();

      expect(find.text('My Receipts'), findsOneWidget);
    },
  );

  testWidgets(
    'ReceiptDetailPage displays attached e-Archive PDF document card',
    (tester) async {
      final repo = _InMemoryReceiptRepository();
      await repo.save(
        Receipt(
          id: 'pdf-1',
          title: 'Laptop Pro',
          purchaseDate: DateTime(2025, 4, 10),
          warrantyMonths: 24,
          storeName: 'Hepsiburada',
          attachmentPaths: const ['/docs/receipt_images/e_arsiv_2025.pdf'],
        ),
      );
      final settingsRepo = _InMemorySettingsRepository();
      final scheduler = _buildScheduler();
      final imageStorage = _MockImageStorage();

      addTearDown(repo.dispose);

      await tester.pumpWidget(
        _buildTestApp(
          repo: repo,
          settingsRepo: settingsRepo,
          scheduler: scheduler,
          imageStorage: imageStorage,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Laptop Pro'));
      await tester.pumpAndSettle();

      expect(find.text('e_arsiv_2025.pdf'), findsOneWidget);
      expect(find.text('PDF Document'), findsOneWidget);
    },
  );
}
