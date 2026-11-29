import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../application/receipt_list/receipt_list_providers.dart';
import '../../domain/entities/warranty_status.dart';
import '../widgets/receipt_image_view.dart';

class ReceiptDetailPage extends ConsumerWidget {
  const ReceiptDetailPage({required this.id, super.key});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final receipt = ref.watch(receiptByIdProvider(id));
    if (receipt == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Receipt')),
        body: const Center(child: Text('Receipt not found.')),
      );
    }

    final status = receipt.warrantyStatus();
    final (statusLabel, statusColor) = switch (status.state) {
      WarrantyState.expired => ('WARRANTY EXPIRED', Colors.red),
      WarrantyState.expiringSoon => (
        status.daysRemaining == 0
            ? 'EXPIRES TODAY'
            : 'D-${status.daysRemaining} (EXPIRING SOON)',
        Colors.orange.shade800,
      ),
      WarrantyState.active => (
        'D-${status.daysRemaining}',
        Colors.green.shade700,
      ),
    };

    return Scaffold(
      appBar: AppBar(title: Text(receipt.title)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (receipt.imagePath != null) ...[
            ReceiptImageView(imagePath: receipt.imagePath!, height: 260),
            const SizedBox(height: 16),
          ],
          _InfoRow(
            label: 'Purchase date',
            value: DateFormat.yMMMd().format(receipt.purchaseDate),
          ),
          _InfoRow(
            label: 'Warranty period',
            value: '${receipt.warrantyMonths} months',
          ),
          _InfoRow(
            label: 'Expiry date',
            value: DateFormat.yMMMd().format(status.expiryDate),
          ),
          if (receipt.notes != null && receipt.notes!.isNotEmpty)
            _InfoRow(label: 'Notes', value: receipt.notes!),
          const SizedBox(height: 16),
          Text(
            statusLabel,
            style: TextStyle(
              color: statusColor,
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(
              '$label:',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }
}
