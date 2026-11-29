import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/app_settings.dart';
import '../providers/core_providers.dart';

/// Reactive controller managing persisted user preferences (theme, locale,
/// and reminder lead days).
class SettingsController extends Notifier<AppSettings> {
  @override
  AppSettings build() {
    return ref.watch(settingsRepositoryProvider).load();
  }

  Future<void> setThemePreference(AppThemePreference preference) async {
    final next = state.copyWith(themePreference: preference);
    state = next;
    await ref.read(settingsRepositoryProvider).save(next);
  }

  Future<void> setLocaleCode(String? localeCode) async {
    final next = localeCode == null
        ? state.copyWith(clearLocaleCode: true)
        : state.copyWith(localeCode: localeCode);
    state = next;
    await ref.read(settingsRepositoryProvider).save(next);
  }

  Future<void> toggleReminderLeadDay(int daysBefore) async {
    final current = {...state.reminderLeadDays};
    if (current.contains(daysBefore)) {
      current.remove(daysBefore);
    } else {
      current.add(daysBefore);
    }
    final sorted = current.toList()..sort((a, b) => b.compareTo(a));
    final next = state.copyWith(reminderLeadDays: sorted);
    state = next;
    await ref.read(settingsRepositoryProvider).save(next);
  }
}

final settingsControllerProvider =
    NotifierProvider<SettingsController, AppSettings>(SettingsController.new);
