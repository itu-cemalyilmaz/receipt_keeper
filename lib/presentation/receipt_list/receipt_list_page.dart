import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../application/receipt_list/receipt_list_providers.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/utils/formatters.dart';
import '../../domain/entities/receipt.dart';
import '../../domain/entities/receipt_category.dart';
import '../../domain/entities/warranty_status.dart';
import '../../domain/services/receipt_query_engine.dart';
import '../../domain/services/warranty_calculator.dart';
import '../widgets/category_l10n.dart';

class ReceiptListPage extends ConsumerStatefulWidget {
  const ReceiptListPage({super.key});

  @override
  ConsumerState<ReceiptListPage> createState() => _ReceiptListPageState();
}

class _ReceiptListPageState extends ConsumerState<ReceiptListPage> {
  final _searchController = TextEditingController();
  Timer? _searchDebounce;

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 180), () {
      if (!mounted) return;
      ref.read(receiptFilterProvider.notifier).setQuery(value);
    });
  }

  void _clearSearchAndFilters() {
    _searchController.clear();
    ref.read(receiptFilterProvider.notifier).clearFilters();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.myReceipts),
        actions: [
          const _SortMenuButton(),
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            tooltip: l10n.settings,
            onPressed: () => context.go('/settings'),
          ),
        ],
      ),
      body: Column(
        children: [
          const _SummarySection(),
          _SearchBarSection(
            controller: _searchController,
            onChanged: _onSearchChanged,
          ),
          const _FilterChipsBar(),
          Expanded(
            child: _ReceiptListBody(onClearFilters: _clearSearchAndFilters),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => context.go('/add'),
        tooltip: l10n.addReceipt,
        child: const Icon(Icons.add),
      ),
    );
  }
}

class _SortMenuButton extends ConsumerWidget {
  const _SortMenuButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final sortField = ref.watch(
      receiptFilterProvider.select((f) => f.sortField),
    );

    return PopupMenuButton<ReceiptSortField>(
      icon: const Icon(Icons.sort),
      initialValue: sortField,
      onSelected: (field) =>
          ref.read(receiptFilterProvider.notifier).setSortField(field),
      itemBuilder: (_) => [
        PopupMenuItem(
          value: ReceiptSortField.expiryDateAsc,
          child: Text(l10n.sortExpiryAsc),
        ),
        PopupMenuItem(
          value: ReceiptSortField.purchaseDateDesc,
          child: Text(l10n.sortPurchaseDesc),
        ),
        PopupMenuItem(
          value: ReceiptSortField.amountDesc,
          child: Text(l10n.sortAmountDesc),
        ),
        PopupMenuItem(
          value: ReceiptSortField.titleAsc,
          child: Text(l10n.sortTitleAsc),
        ),
      ],
    );
  }
}

class _SummarySection extends ConsumerWidget {
  const _SummarySection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(receiptSummaryProvider);
    if (summary.totalCount == 0) return const SizedBox.shrink();

    final l10n = AppLocalizations.of(context)!;
    final localeName = Localizations.localeOf(context).toLanguageTag();
    final colorScheme = Theme.of(context).colorScheme;
    final protectedText = summary.protectedValueByCurrency.entries
        .map(
          (entry) =>
              '${AppFormatters.formatAmount(entry.value, localeName)} ${entry.key}',
        )
        .join(' · ');

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      child: Card(
        color: colorScheme.surfaceContainerLow,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _MetricPill(
                    label: l10n.summaryActive,
                    count: summary.activeCount,
                    color: Colors.green.shade700,
                  ),
                  _MetricPill(
                    label: l10n.summaryExpiring,
                    count: summary.expiringSoonCount,
                    color: Colors.orange.shade800,
                  ),
                  _MetricPill(
                    label: l10n.summaryExpired,
                    count: summary.expiredCount,
                    color: Colors.red.shade700,
                  ),
                ],
              ),
              if (protectedText.isNotEmpty) ...[
                const Divider(height: 16),
                Row(
                  children: [
                    Icon(
                      Icons.verified_user_outlined,
                      size: 16,
                      color: colorScheme.primary,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '${l10n.summaryProtected}: $protectedText',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _SearchBarSection extends ConsumerWidget {
  const _SearchBarSection({required this.controller, required this.onChanged});

  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final hasQuery = ref.watch(
      receiptFilterProvider.select((f) => f.query.isNotEmpty),
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        decoration: InputDecoration(
          hintText: l10n.searchHint,
          prefixIcon: const Icon(Icons.search),
          suffixIcon: hasQuery
              ? IconButton(
                  icon: const Icon(Icons.clear),
                  onPressed: () {
                    controller.clear();
                    ref.read(receiptFilterProvider.notifier).setQuery('');
                  },
                )
              : null,
        ),
      ),
    );
  }
}

class _FilterChipsBar extends ConsumerWidget {
  const _FilterChipsBar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final (statusFilter, categoryFilter) = ref.watch(
      receiptFilterProvider.select((f) => (f.statusFilter, f.categoryFilter)),
    );

    return SizedBox(
      height: 46,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        children: [
          _StatusChip(
            label: l10n.filterAll,
            selected: statusFilter == ReceiptStatusFilter.all,
            onSelected: () => ref
                .read(receiptFilterProvider.notifier)
                .setStatusFilter(ReceiptStatusFilter.all),
          ),
          const SizedBox(width: 8),
          _StatusChip(
            label: l10n.filterActive,
            selected: statusFilter == ReceiptStatusFilter.active,
            onSelected: () => ref
                .read(receiptFilterProvider.notifier)
                .setStatusFilter(ReceiptStatusFilter.active),
          ),
          const SizedBox(width: 8),
          _StatusChip(
            label: l10n.filterExpiringSoon,
            selected: statusFilter == ReceiptStatusFilter.expiringSoon,
            onSelected: () => ref
                .read(receiptFilterProvider.notifier)
                .setStatusFilter(ReceiptStatusFilter.expiringSoon),
          ),
          const SizedBox(width: 8),
          _StatusChip(
            label: l10n.filterExpired,
            selected: statusFilter == ReceiptStatusFilter.expired,
            onSelected: () => ref
                .read(receiptFilterProvider.notifier)
                .setStatusFilter(ReceiptStatusFilter.expired),
          ),
          const SizedBox(width: 8),
          PopupMenuButton<ReceiptCategory?>(
            onSelected: (cat) =>
                ref.read(receiptFilterProvider.notifier).setCategoryFilter(cat),
            itemBuilder: (_) => [
              PopupMenuItem<ReceiptCategory?>(
                value: null,
                child: Text(l10n.allCategories),
              ),
              for (final category in ReceiptCategory.values)
                PopupMenuItem<ReceiptCategory?>(
                  value: category,
                  child: Row(
                    children: [
                      Icon(category.icon, size: 18),
                      const SizedBox(width: 8),
                      Text(category.localizedLabel(l10n)),
                    ],
                  ),
                ),
            ],
            child: Chip(
              avatar: Icon(
                categoryFilter?.icon ?? Icons.category_outlined,
                size: 16,
              ),
              label: Text(
                categoryFilter?.localizedLabel(l10n) ?? l10n.allCategories,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReceiptListBody extends ConsumerWidget {
  const _ReceiptListBody({required this.onClearFilters});

  final VoidCallback onClearFilters;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final localeName = Localizations.localeOf(context).toLanguageTag();
    final receiptsAsync = ref.watch(filteredReceiptsProvider);
    final hasActiveFilters = ref.watch(
      receiptFilterProvider.select((f) => f.hasActiveFilters),
    );

    return receiptsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(l10n.failedToLoadReceipts(error.toString())),
        ),
      ),
      data: (receipts) {
        if (receipts.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    hasActiveFilters
                        ? Icons.search_off
                        : Icons.receipt_long_outlined,
                    size: 48,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    hasActiveFilters
                        ? l10n.noMatchingReceipts
                        : l10n.noReceiptsYet,
                    textAlign: TextAlign.center,
                  ),
                  if (hasActiveFilters) ...[
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: onClearFilters,
                      child: Text(l10n.clearFilters),
                    ),
                  ],
                ],
              ),
            ),
          );
        }

        final today = WarrantyCalculator.dateOnly(DateTime.now());
        return ListView.builder(
          padding: const EdgeInsets.only(top: 4, bottom: 88),
          cacheExtent: 500,
          itemCount: receipts.length,
          itemBuilder: (_, index) {
            final receipt = receipts[index];
            return _ReceiptCard(
              key: ValueKey(receipt.id),
              receipt: receipt,
              localeName: localeName,
              referenceDate: today,
            );
          },
        );
      },
    );
  }
}

class _MetricPill extends StatelessWidget {
  const _MetricPill({
    required this.label,
    required this.count,
    required this.color,
  });

  final String label;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '$count',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        Text(label, style: Theme.of(context).textTheme.labelSmall),
      ],
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final bool selected;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    return FilterChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onSelected(),
    );
  }
}

class _ReceiptCard extends StatelessWidget {
  const _ReceiptCard({
    required this.receipt,
    required this.localeName,
    required this.referenceDate,
    super.key,
  });

  final Receipt receipt;
  final String localeName;
  final DateTime referenceDate;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final status = receipt.warrantyStatus(referenceDate: referenceDate);
    final (badgeText, badgeColor) = switch (status.state) {
      WarrantyState.expired => (l10n.statusExpired, Colors.red.shade700),
      WarrantyState.expiringSoon => (
        status.daysRemaining == 0
            ? l10n.statusExpiresToday
            : l10n.statusDaysRemaining(status.daysRemaining),
        Colors.orange.shade800,
      ),
      WarrantyState.active => (
        l10n.statusDaysRemaining(status.daysRemaining),
        Colors.green.shade700,
      ),
    };

    final subtitleParts = <String>[
      if (receipt.storeName != null && receipt.storeName!.isNotEmpty)
        receipt.storeName!,
      '${l10n.purchasedLabel}: ${AppFormatters.formatDate(receipt.purchaseDate, localeName)}',
      if (receipt.amount != null)
        '${AppFormatters.formatAmount(receipt.amount!, localeName)} ${receipt.currency}',
    ];

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: badgeColor.withValues(alpha: 0.12),
          foregroundColor: badgeColor,
          child: Icon(receipt.category.icon, size: 20),
        ),
        title: Text(
          receipt.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text(
          subtitleParts.join(' · '),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: Text(
          badgeText,
          style: TextStyle(color: badgeColor, fontWeight: FontWeight.w700),
        ),
        onTap: () => context.go('/detail/${receipt.id}'),
      ),
    );
  }
}
