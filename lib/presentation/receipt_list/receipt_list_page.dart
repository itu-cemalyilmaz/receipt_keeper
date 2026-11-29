import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../application/receipt_list/receipt_list_providers.dart';
import '../../domain/entities/receipt.dart';
import '../../domain/entities/warranty_status.dart';

class ReceiptListPage extends ConsumerWidget {
  const ReceiptListPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final receiptsAsync = ref.watch(receiptListStreamProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('My Receipts')),
      body: receiptsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('Failed to load receipts: $error'),
          ),
        ),
        data: (receipts) {
          if (receipts.isEmpty) {
            return const Center(
              child: Text('No receipts yet. Tap + to add your first receipt.'),
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.symmetric(vertical: 8),
            itemCount: receipts.length,
            itemBuilder: (_, index) => _ReceiptCard(receipt: receipts[index]),
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => context.go('/add'),
        tooltip: 'Add receipt',
        child: const Icon(Icons.add),
      ),
    );
  }
}

class _ReceiptCard extends StatelessWidget {
  const _ReceiptCard({required this.receipt});

  final Receipt receipt;

  @override
  Widget build(BuildContext context) {
    final status = receipt.warrantyStatus();
    final (badgeText, badgeColor, leadingIcon) = switch (status.state) {
      WarrantyState.expired => (
        'EXPIRED',
        Colors.red,
        Icons.warning_amber_rounded,
      ),
      WarrantyState.expiringSoon => (
        status.daysRemaining == 0 ? 'TODAY' : 'D-${status.daysRemaining}',
        Colors.orange.shade800,
        Icons.schedule,
      ),
      WarrantyState.active => (
        'D-${status.daysRemaining}',
        Colors.green.shade700,
        Icons.receipt_long,
      ),
    };

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: ListTile(
        leading: Icon(leadingIcon, color: badgeColor),
        title: Text(receipt.title),
        subtitle: Text(
          'Purchased: ${DateFormat.yMMMd().format(receipt.purchaseDate)}',
        ),
        trailing: Text(
          badgeText,
          style: TextStyle(color: badgeColor, fontWeight: FontWeight.w600),
        ),
        onTap: () => context.go('/detail/${receipt.id}'),
      ),
    );
  }
}
