import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../application/settings/settings_controller.dart';
import '../../core/l10n/app_localizations.dart';
import '../../domain/entities/app_settings.dart';

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final settings = ref.watch(settingsControllerProvider);
    final controller = ref.read(settingsControllerProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settings)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            l10n.appearanceSection,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          SegmentedButton<AppThemePreference>(
            segments: [
              ButtonSegment(
                value: AppThemePreference.system,
                label: Text(l10n.themeSystem),
                icon: const Icon(Icons.brightness_auto),
              ),
              ButtonSegment(
                value: AppThemePreference.light,
                label: Text(l10n.themeLight),
                icon: const Icon(Icons.light_mode_outlined),
              ),
              ButtonSegment(
                value: AppThemePreference.dark,
                label: Text(l10n.themeDark),
                icon: const Icon(Icons.dark_mode_outlined),
              ),
            ],
            selected: {settings.themePreference},
            onSelectionChanged: (selection) =>
                controller.setThemePreference(selection.first),
          ),
          const SizedBox(height: 24),
          Text(
            l10n.languageSection,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          SegmentedButton<String>(
            segments: [
              ButtonSegment(value: 'system', label: Text(l10n.languageSystem)),
              ButtonSegment(value: 'en', label: Text(l10n.languageEnglish)),
              ButtonSegment(value: 'tr', label: Text(l10n.languageTurkish)),
            ],
            selected: {settings.localeCode ?? 'system'},
            onSelectionChanged: (selection) {
              final chosen = selection.first;
              controller.setLocaleCode(chosen == 'system' ? null : chosen);
            },
          ),
          const SizedBox(height: 24),
          Text(
            l10n.remindersSection,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 4),
          Text(
            l10n.remindersSubtitle,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            children: [
              for (final days in availableReminderLeadDays)
                FilterChip(
                  label: Text(l10n.daysBefore(days)),
                  selected: settings.reminderLeadDays.contains(days),
                  onSelected: (_) => controller.toggleReminderLeadDay(days),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
