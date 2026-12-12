import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../presentation/receipt_detail/receipt_detail_page.dart';
import '../../presentation/receipt_form/receipt_form_page.dart';
import '../../presentation/receipt_list/receipt_list_page.dart';
import '../../presentation/settings/settings_page.dart';
import '../../presentation/splash/splash_page.dart';

/// Controls whether the branded animated splash intro runs on launch.
/// Overridden to `true` in `main.dart`; defaults to `false` for fast widget tests.
final showSplashOnLaunchProvider = Provider<bool>((_) => false);

/// Application router hoisted into a Riverpod provider so rebuilds never
/// recreate navigation state.
final appRouterProvider = Provider<GoRouter>((ref) {
  final showSplash = ref.watch(showSplashOnLaunchProvider);

  final router = GoRouter(
    initialLocation: showSplash ? '/splash' : '/',
    routes: [
      GoRoute(path: '/splash', builder: (_, _) => const SplashPage()),
      GoRoute(
        path: '/',
        pageBuilder: (context, state) => CustomTransitionPage<void>(
          key: state.pageKey,
          transitionDuration: const Duration(milliseconds: 280),
          transitionsBuilder: (_, animation, _, child) =>
              FadeTransition(opacity: animation, child: child),
          child: const ReceiptListPage(),
        ),
        routes: [
          GoRoute(path: 'add', builder: (_, _) => const ReceiptFormPage()),
          GoRoute(
            path: 'detail/:id',
            builder: (_, state) =>
                ReceiptDetailPage(id: state.pathParameters['id']!),
          ),
          GoRoute(
            path: 'edit/:id',
            builder: (_, state) =>
                ReceiptFormPage(receiptId: state.pathParameters['id']!),
          ),
          GoRoute(path: 'settings', builder: (_, _) => const SettingsPage()),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
