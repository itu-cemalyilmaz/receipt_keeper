import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:receipt_keeper/data/local/hive_init.dart';
import 'package:receipt_keeper/data/local/hive_settings_repository.dart';
import 'package:receipt_keeper/domain/entities/app_settings.dart';

void main() {
  late Directory tempDir;
  late HiveSettingsRepository repo;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('receipt_settings_test');
    final bootstrap = await initHive(testDirectoryPath: tempDir.path);
    repo = HiveSettingsRepository(bootstrap.settingsBox);
  });

  tearDown(() async {
    await Hive.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test(
    'loads sensible defaults on fresh install and persists updates',
    () async {
      final defaults = repo.load();
      expect(defaults.themePreference, AppThemePreference.system);
      expect(defaults.localeCode, isNull);
      expect(defaults.reminderLeadDays, [30, 7, 1]);

      const updated = AppSettings(
        themePreference: AppThemePreference.dark,
        localeCode: 'tr',
        reminderLeadDays: [1, 30],
      );
      await repo.save(updated);

      final reloaded = repo.load();
      expect(reloaded.themePreference, AppThemePreference.dark);
      expect(reloaded.localeCode, 'tr');
      expect(reloaded.reminderLeadDays, [30, 1]);
    },
  );
}
