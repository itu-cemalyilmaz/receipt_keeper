import '../entities/app_settings.dart';

/// Persistence contract for user preferences.
abstract interface class SettingsRepository {
  AppSettings load();
  Future<void> save(AppSettings settings);
}
