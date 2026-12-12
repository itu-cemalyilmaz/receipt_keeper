import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../application/providers/core_providers.dart';
import '../../application/settings/settings_controller.dart';
import '../../core/l10n/app_localizations.dart';
import '../../domain/entities/app_settings.dart';
import '../../domain/entities/backup_models.dart';

enum _ExportMode { standardZip, encryptedAes256 }

class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  bool _isBusy = false;

  @override
  Widget build(BuildContext context) {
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
          const SizedBox(height: 28),
          Text(
            l10n.dataBackupSection,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.archive_outlined),
                  title: Text(l10n.exportBackup),
                  subtitle: Text(l10n.exportBackupSubtitle),
                  enabled: !_isBusy,
                  onTap: _exportBackup,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.unarchive_outlined),
                  title: Text(l10n.restoreBackup),
                  subtitle: Text(l10n.restoreBackupSubtitle),
                  enabled: !_isBusy,
                  onTap: _restoreBackup,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.cleaning_services_outlined),
                  title: Text(l10n.cleanupOrphanPhotos),
                  enabled: !_isBusy,
                  onTap: _cleanupOrphanPhotos,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _exportBackup() async {
    final l10n = AppLocalizations.of(context)!;
    final mode = await showDialog<_ExportMode>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.exportBackupModeTitle),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(l10n.cancel),
          ),
          OutlinedButton(
            onPressed: () =>
                Navigator.of(dialogContext).pop(_ExportMode.standardZip),
            child: Text(l10n.exportStandardZip),
          ),
          FilledButton.icon(
            icon: const Icon(Icons.lock_outline, size: 18),
            onPressed: () =>
                Navigator.of(dialogContext).pop(_ExportMode.encryptedAes256),
            label: Text(l10n.exportEncryptedZip),
          ),
        ],
      ),
    );
    if (mode == null || !mounted) return;

    String? password;
    if (mode == _ExportMode.encryptedAes256) {
      password = await _promptNewPassword(l10n);
      if (password == null || !mounted) return;
    }

    setState(() => _isBusy = true);
    try {
      final result = await ref
          .read(backupArchiveServiceProvider)
          .exportBackup(password: password);
      await Share.shareXFiles([
        XFile(result.archivePath),
      ], subject: 'Receipt Keeper Backup');
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.backupOperationFailed(error.toString()))),
        );
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<String?> _promptNewPassword(AppLocalizations l10n) async {
    final formKey = GlobalKey<FormState>();
    final passCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();

    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.backupPasswordTitle),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: passCtrl,
                obscureText: true,
                decoration: InputDecoration(labelText: l10n.backupPasswordHint),
                validator: (v) => (v == null || v.length < 6)
                    ? l10n.backupPasswordMinLength
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: confirmCtrl,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: l10n.backupPasswordConfirmHint,
                ),
                validator: (v) =>
                    v != passCtrl.text ? l10n.backupPasswordMismatch : null,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState?.validate() ?? false) {
                Navigator.of(dialogContext).pop(passCtrl.text);
              }
            },
            child: Text(l10n.continueAction),
          ),
        ],
      ),
    );

    passCtrl.dispose();
    confirmCtrl.dispose();
    return result;
  }

  Future<String?> _promptExistingPassword(AppLocalizations l10n) async {
    final passCtrl = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.enterBackupPasswordTitle),
        content: TextField(
          controller: passCtrl,
          obscureText: true,
          autofocus: true,
          decoration: InputDecoration(labelText: l10n.backupPasswordHint),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(passCtrl.text),
            child: Text(l10n.continueAction),
          ),
        ],
      ),
    );
    passCtrl.dispose();
    return result;
  }

  Future<void> _restoreBackup() async {
    final l10n = AppLocalizations.of(context)!;
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['zip'],
    );
    final zipPath = picked?.files.single.path;
    if (zipPath == null || !mounted) return;

    final backupService = ref.read(backupArchiveServiceProvider);
    final isEncrypted = await backupService.isEncryptedBackup(zipPath);
    if (!mounted) return;

    String? password;
    if (isEncrypted) {
      password = await _promptExistingPassword(l10n);
      if (password == null || password.isEmpty || !mounted) return;
    }

    final policy = await showDialog<BackupConflictPolicy>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.backupConflictTitle),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(l10n.cancel),
          ),
          OutlinedButton(
            onPressed: () => Navigator.of(
              dialogContext,
            ).pop(BackupConflictPolicy.skipExisting),
            child: Text(l10n.backupConflictSkip),
          ),
          FilledButton(
            onPressed: () => Navigator.of(
              dialogContext,
            ).pop(BackupConflictPolicy.overwriteExisting),
            child: Text(l10n.backupConflictOverwrite),
          ),
        ],
      ),
    );
    if (policy == null || !mounted) return;

    setState(() => _isBusy = true);
    try {
      final leadDays = ref.read(settingsControllerProvider).reminderLeadDays;
      final summary = await backupService.importBackup(
        zipPath,
        password: password,
        conflictPolicy: policy,
        reminderLeadDays: leadDays,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              l10n.backupImportSuccess(
                summary.importedCount,
                summary.overwrittenCount,
                summary.skippedCount,
              ),
            ),
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.backupOperationFailed(error.toString()))),
        );
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _cleanupOrphanPhotos() async {
    final l10n = AppLocalizations.of(context)!;
    setState(() => _isBusy = true);
    try {
      final activePaths = ref
          .read(receiptRepositoryProvider)
          .getAll()
          .expand((receipt) => receipt.allMediaPaths)
          .toSet();
      final removed = await ref
          .read(imageStorageProvider)
          .purgeOrphanedImages(activePaths);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.cleanupOrphanPhotosResult(removed))),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.backupOperationFailed(error.toString()))),
        );
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }
}
