import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../data/repositories/providers.dart';
import '../../data/models/receipt.dart';

class ReceiptListPage extends ConsumerWidget {
  const ReceiptListPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final receipts = ref.watch(receiptRepoProvider).getAll()
      ..sort((a, b) => a.expiryDate.compareTo(b.expiryDate));

    return Scaffold(
      appBar: AppBar(title: const Text('Faturalarım')),
      body: receipts.isEmpty
          ? const Center(child: Text('Henüz kayıt yok'))
          : ListView.builder(
              itemCount: receipts.length,
              itemBuilder: (_, i) => _ReceiptCard(receipt: receipts[i]),
            ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => context.go('/add'),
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
    final daysLeft = receipt.expiryDate.difference(DateTime.now()).inDays;
    final expired = daysLeft < 0;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: ListTile(
        leading: Icon(expired ? Icons.warning : Icons.receipt),
        title: Text(receipt.title),
        subtitle:
            Text('Satın alma: ${DateFormat.yMd().format(receipt.purchaseDate)}'),
        trailing: Text(
          expired ? 'SÜRE DOLDU' : 'D-$daysLeft',
          style: TextStyle(color: expired ? Colors.red : Colors.green),
        ),
        onTap: () => context.go('/detail/${receipt.id}'),
      ),
    );
  }
}
