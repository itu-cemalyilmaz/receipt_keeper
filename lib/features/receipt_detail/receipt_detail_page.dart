import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../data/repositories/providers.dart';

class ReceiptDetailPage extends ConsumerWidget {
  const ReceiptDetailPage({required this.id, super.key});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final receipt = ref.watch(receiptRepoProvider).getById(id);
    if (receipt == null) {
      return const Scaffold(body: Center(child: Text('Kayıt bulunamadı')));
    }

    return Scaffold(
      appBar: AppBar(title: Text(receipt.title)),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: ListView(
          children: [
            if (receipt.imagePath != null) Image.file(File(receipt.imagePath!)),
            const SizedBox(height: 12),
            _row('Satın alma', DateFormat.yMd().format(receipt.purchaseDate)),
            _row('Garanti süresi', '${receipt.warrantyMonths} ay'),
            _row('Bitiş', DateFormat.yMd().format(receipt.expiryDate)),
            const SizedBox(height: 12),
            Text(
              receipt.isExpired
                  ? 'GARANTİ SÜRESİ DOLDU'
                  : 'D-${receipt.expiryDate.difference(DateTime.now()).inDays}',
              style: TextStyle(
                color: receipt.isExpired ? Colors.red : Colors.green,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Text('$label: ', style: const TextStyle(fontWeight: FontWeight.bold)),
            Expanded(child: Text(value)),
          ],
        ),
      );
}
