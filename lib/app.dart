import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:receipt_keeper/features/add_receipt/add_receipt_page.dart';
import 'package:receipt_keeper/features/receipt_detail/receipt_detail_page.dart';
import 'package:receipt_keeper/features/receipt_list/receipt_list_page.dart';

class ReceiptKeeperApp extends StatelessWidget {
  const ReceiptKeeperApp({super.key});

  @override
  Widget build(BuildContext context) {
    final router = GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(
          path: '/',
          builder: (_, __) => const ReceiptListPage(),
          routes: [
            GoRoute(
              path: 'add',
              builder: (_, __) => const AddReceiptPage(),
            ),
            GoRoute(
              path: 'detail/:id',
              builder: (_, state) =>
                  ReceiptDetailPage(id: state.pathParameters['id']!),
            ),
          ],
        ),
      ],
    );

    return MaterialApp.router(
      title: 'Receipt Keeper',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal),
        useMaterial3: true,
      ),
      routerConfig: router,
    );
  }
}
