import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../../application/receipt_form/receipt_actions_service.dart';
import '../../application/receipt_list/receipt_list_providers.dart';
import '../../core/l10n/app_localizations.dart';
import '../../domain/entities/receipt.dart';
import '../../domain/entities/warranty_status.dart';
import '../widgets/category_l10n.dart';
import '../widgets/receipt_image_view.dart';

class ReceiptDetailPage extends ConsumerWidget {
  const ReceiptDetailPage({required this.id, super.key});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final localeName = Localizations.localeOf(context).toLanguageTag();
    final receipt = ref.watch(receiptByIdProvider(id));

    if (receipt == null) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.receiptDetail)),
        body: Center(child: Text(l10n.receiptNotFound)),
      );
    }

    final status = receipt.warrantyStatus();
    final (statusLabel, statusColor) = switch (status.state) {
      WarrantyState.expired => (
        l10n.statusWarrantyExpired,
        Colors.red.shade700,
      ),
      WarrantyState.expiringSoon => (
        status.daysRemaining == 0
            ? l10n.statusExpiresTodayLong
            : l10n.statusExpiringSoonBadge(status.daysRemaining),
        Colors.orange.shade800,
      ),
      WarrantyState.active => (
        l10n.statusDaysRemaining(status.daysRemaining),
        Colors.green.shade700,
      ),
    };

    return Scaffold(
      appBar: AppBar(
        title: Text(receipt.title),
        actions: [
          IconButton(
            icon: const Icon(Icons.share_outlined),
            tooltip: l10n.share,
            onPressed: () => _shareReceipt(receipt, status, localeName),
          ),
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            tooltip: l10n.edit,
            onPressed: () => context.go('/edit/${receipt.id}'),
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline),
            tooltip: l10n.delete,
            onPressed: () => _confirmAndDelete(context, ref, receipt),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (receipt.imagePath != null) ...[
            ReceiptImageView(
              imagePath: receipt.imagePath!,
              height: 260,
              enableZoom: true,
            ),
            const SizedBox(height: 16),
          ],
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: statusColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                Icon(
                  status.isExpired
                      ? Icons.warning_amber_rounded
                      : Icons.verified_outlined,
                  color: statusColor,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    statusLabel,
                    style: TextStyle(
                      color: statusColor,
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (receipt.storeName != null && receipt.storeName!.isNotEmpty)
            _InfoRow(
              label: l10n.storeNameLabel.split(' (').first,
              value: receipt.storeName!,
            ),
          _InfoRow(
            label: l10n.categoryLabel,
            value: receipt.category.localizedLabel(l10n),
          ),
          _InfoRow(
            label: l10n.purchaseDateLabel,
            value: DateFormat.yMMMd(localeName).format(receipt.purchaseDate),
          ),
          _InfoRow(
            label: l10n.warrantyPeriodLabel,
            value: l10n.warrantyMonthsValue(receipt.warrantyMonths),
          ),
          _InfoRow(
            label: l10n.expiryDateLabel,
            value: DateFormat.yMMMd(localeName).format(status.expiryDate),
          ),
          if (receipt.amount != null)
            _InfoRow(
              label: l10n.amountLabel.split(' (').first,
              value:
                  '${NumberFormat.decimalPatternDigits(locale: localeName, decimalDigits: 2).format(receipt.amount)} ${receipt.currency}',
            ),
          if (receipt.serialNumber != null && receipt.serialNumber!.isNotEmpty)
            _InfoRow(
              label: l10n.serialNumberLabel.split(' (').first,
              value: receipt.serialNumber!,
            ),
          if (receipt.notes != null && receipt.notes!.isNotEmpty)
            _InfoRow(
              label: l10n.notesLabel.split(' (').first,
              value: receipt.notes!,
            ),
          if (receipt.extractedOcrText != null &&
              receipt.extractedOcrText!.isNotEmpty) ...[
            const SizedBox(height: 12),
            Card(
              child: ExpansionTile(
                leading: const Icon(Icons.document_scanner_outlined),
                title: Text(l10n.ocrRawTextLabel),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: SelectableText(
                      receipt.extractedOcrText!,
                      style: Theme.of(
                        context,
                      ).textTheme.bodySmall?.copyWith(fontFamily: 'monospace'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _shareReceipt(
    Receipt receipt,
    WarrantyStatus status,
    String localeName,
  ) async {
    final summary = StringBuffer()
      ..writeln(receipt.title)
      ..writeln(
        'Purchase Date: ${DateFormat.yMMMd(localeName).format(receipt.purchaseDate)}',
      )
      ..writeln(
        'Warranty Expiry: ${DateFormat.yMMMd(localeName).format(status.expiryDate)} (${receipt.warrantyMonths} months)',
      );
    if (receipt.storeName != null && receipt.storeName!.isNotEmpty) {
      summary.writeln('Store: ${receipt.storeName}');
    }
    if (receipt.amount != null) {
      summary.writeln(
        'Amount: ${receipt.amount!.toStringAsFixed(2)} ${receipt.currency}',
      );
    }
    if (receipt.serialNumber != null && receipt.serialNumber!.isNotEmpty) {
      summary.writeln('Serial / Invoice No.: ${receipt.serialNumber}');
    }

    final imagePath = receipt.imagePath;
    if (imagePath != null && File(imagePath).existsSync()) {
      await Share.shareXFiles(
        [XFile(imagePath)],
        text: summary.toString().trim(),
        subject: receipt.title,
      );
    } else {
      await Share.share(summary.toString().trim(), subject: receipt.title);
    }
  }

  Future<void> _confirmAndDelete(
    BuildContext context,
    WidgetRef ref,
    Receipt receipt,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.deleteReceiptTitle),
        content: Text(l10n.deleteReceiptMessage(receipt.title)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    await ref.read(receiptActionsProvider).deleteReceipt(receipt);
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.receiptDeleted)));
      context.go('/');
    }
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
            width: 140,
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
