import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'application/providers/core_providers.dart';
import 'application/settings/settings_controller.dart';
import 'core/l10n/app_localizations.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'domain/entities/app_settings.dart';

class ReceiptKeeperApp extends ConsumerStatefulWidget {
  const ReceiptKeeperApp({super.key});

  @override
  ConsumerState<ReceiptKeeperApp> createState() => _ReceiptKeeperAppState();
}

class _ReceiptKeeperAppState extends ConsumerState<ReceiptKeeperApp> {
  StreamSubscription<String>? _notificationTapSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _bindDeepLinks());
  }

  Future<void> _bindDeepLinks() async {
    if (!mounted) return;
    final scheduler = ref.read(notificationSchedulerProvider);
    final router = ref.read(appRouterProvider);

    _notificationTapSub = scheduler.notificationTaps.listen((receiptId) {
      if (!mounted || receiptId.isEmpty) return;
      router.go('/detail/$receiptId');
    });

    try {
      final initialReceiptId = await scheduler
          .getInitialNotificationReceiptId();
      if (mounted && initialReceiptId != null && initialReceiptId.isNotEmpty) {
        router.go('/detail/$initialReceiptId');
      }
    } catch (_) {
      // Ignore on unsupported desktop/test platforms.
    }
  }

  @override
  void dispose() {
    _notificationTapSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(appRouterProvider);
    final (themePreference, localeCode) = ref.watch(
      settingsControllerProvider.select(
        (settings) => (settings.themePreference, settings.localeCode),
      ),
    );

    final themeMode = switch (themePreference) {
      AppThemePreference.system => ThemeMode.system,
      AppThemePreference.light => ThemeMode.light,
      AppThemePreference.dark => ThemeMode.dark,
    };

    return MaterialApp.router(
      onGenerateTitle: (context) =>
          AppLocalizations.of(context)?.appTitle ?? 'Receipt Keeper',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeMode,
      locale: localeCode != null ? Locale(localeCode) : null,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      routerConfig: router,
    );
  }
}
