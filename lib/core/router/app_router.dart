import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../presentation/receipt_detail/receipt_detail_page.dart';
import '../../presentation/receipt_form/add_receipt_page.dart';
import '../../presentation/receipt_list/receipt_list_page.dart';

/// Application router hoisted into a Riverpod provider so rebuilds never
/// recreate navigation state.
final appRouterProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => const ReceiptListPage(),
        routes: [
          GoRoute(path: 'add', builder: (_, _) => const AddReceiptPage()),
          GoRoute(
            path: 'detail/:id',
            builder: (_, state) =>
                ReceiptDetailPage(id: state.pathParameters['id']!),
          ),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
