import 'package:hive_ce/hive.dart';

import '../../domain/entities/app_settings.dart';
import '../../domain/repositories/settings_repository.dart';

/// Hive CE persistence implementation for [AppSettings].
class HiveSettingsRepository implements SettingsRepository {
  HiveSettingsRepository(this._box);

  static const String _themeKey = 'theme_preference';
  static const String _localeKey = 'locale_code';
  static const String _leadDaysKey = 'reminder_lead_days';

  final Box<dynamic> _box;

  @override
  AppSettings load() {
    final themeName = _box.get(_themeKey) as String?;
    final themePreference = AppThemePreference.values.firstWhere(
      (value) => value.name == themeName,
      orElse: () => AppThemePreference.system,
    );

    final localeCode = _box.get(_localeKey) as String?;
    final rawLeadDays = _box.get(_leadDaysKey);
    final leadDays = rawLeadDays is List
        ? (rawLeadDays.whereType<num>().map((n) => n.toInt()).toList()
            ..sort((a, b) => b.compareTo(a)))
        : const [30, 7, 1];

    return AppSettings(
      themePreference: themePreference,
      localeCode: localeCode,
      reminderLeadDays: leadDays,
    );
  }

  @override
  Future<void> save(AppSettings settings) async {
    final sortedDays = [...settings.reminderLeadDays]
      ..sort((a, b) => b.compareTo(a));
    await _box.putAll({
      _themeKey: settings.themePreference.name,
      _localeKey: settings.localeCode,
      _leadDaysKey: sortedDays,
    });
  }
}
