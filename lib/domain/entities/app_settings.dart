import 'package:meta/meta.dart';

/// User-selectable application appearance modes.
enum AppThemePreference { system, light, dark }

/// Available reminder tiers (days prior to warranty expiration).
const List<int> availableReminderLeadDays = [30, 7, 1];

/// Immutable application preferences persisted offline.
@immutable
class AppSettings {
  const AppSettings({
    this.themePreference = AppThemePreference.system,
    this.localeCode,
    this.reminderLeadDays = const [30, 7, 1],
  });

  final AppThemePreference themePreference;

  /// `'en'`, `'tr'`, or `null` to follow system locale.
  final String? localeCode;

  /// Sorted descending list of reminder offsets in days before expiry.
  final List<int> reminderLeadDays;

  AppSettings copyWith({
    AppThemePreference? themePreference,
    String? localeCode,
    bool clearLocaleCode = false,
    List<int>? reminderLeadDays,
  }) {
    return AppSettings(
      themePreference: themePreference ?? this.themePreference,
      localeCode: clearLocaleCode ? null : (localeCode ?? this.localeCode),
      reminderLeadDays: reminderLeadDays ?? this.reminderLeadDays,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! AppSettings) return false;
    if (themePreference != other.themePreference ||
        localeCode != other.localeCode ||
        reminderLeadDays.length != other.reminderLeadDays.length) {
      return false;
    }
    for (var i = 0; i < reminderLeadDays.length; i++) {
      if (reminderLeadDays[i] != other.reminderLeadDays[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    themePreference,
    localeCode,
    Object.hashAll(reminderLeadDays),
  );
}
