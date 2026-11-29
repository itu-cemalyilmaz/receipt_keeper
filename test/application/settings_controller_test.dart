import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:receipt_keeper/application/providers/core_providers.dart';
import 'package:receipt_keeper/application/settings/settings_controller.dart';
import 'package:receipt_keeper/domain/entities/app_settings.dart';
import 'package:receipt_keeper/domain/repositories/settings_repository.dart';

class _FakeSettingsRepository implements SettingsRepository {
  _FakeSettingsRepository([AppSettings? initial])
    : current = initial ?? const AppSettings();

  AppSettings current;
  int saveCalls = 0;

  @override
  AppSettings load() => current;

  @override
  Future<void> save(AppSettings settings) async {
    current = settings;
    saveCalls++;
  }
}

void main() {
  test(
    'SettingsController updates theme, locale, and reminder lead days',
    () async {
      final fakeRepo = _FakeSettingsRepository();
      final container = ProviderContainer(
        overrides: [settingsRepositoryProvider.overrideWithValue(fakeRepo)],
      );
      addTearDown(container.dispose);

      final notifier = container.read(settingsControllerProvider.notifier);
      expect(
        container.read(settingsControllerProvider).themePreference,
        AppThemePreference.system,
      );

      await notifier.setThemePreference(AppThemePreference.dark);
      expect(
        container.read(settingsControllerProvider).themePreference,
        AppThemePreference.dark,
      );

      await notifier.setLocaleCode('tr');
      expect(container.read(settingsControllerProvider).localeCode, 'tr');

      await notifier.setLocaleCode(null);
      expect(container.read(settingsControllerProvider).localeCode, isNull);

      // Toggle off 7 days, verify descending order preserved.
      await notifier.toggleReminderLeadDay(7);
      expect(container.read(settingsControllerProvider).reminderLeadDays, [
        30,
        1,
      ]);

      // Toggle 7 days back on, verify sorted descending.
      await notifier.toggleReminderLeadDay(7);
      expect(container.read(settingsControllerProvider).reminderLeadDays, [
        30,
        7,
        1,
      ]);
      expect(fakeRepo.saveCalls, 5);
    },
  );
}
