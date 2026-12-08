import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/tour/tour_controller.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/munim_logo.dart';
import '../../domain/models/finance_models.dart';
import '../../providers/finance_provider.dart';
import '../../providers/settings_provider.dart';
import '../import/sms_import_sheet.dart';
import 'add_transaction_sheet.dart';

class TransactionsScreen extends ConsumerStatefulWidget {
  const TransactionsScreen({super.key});

  @override
  ConsumerState<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends ConsumerState<TransactionsScreen> {
  String _query = '';
  TransactionType? _typeFilter;
  String? _categoryFilter;
  bool _onlySelectedMonth = true;

  @override
  Widget build(BuildContext context) {
    final finance = ref.watch(financeProvider);
    final strings = ref.watch(stringsProvider);
    final fColors = Theme.of(context).extension<FinanceColors>()!;
    final catMap = finance.categoryMap;
    final accMap = finance.accountMap;

    final base = _onlySelectedMonth ? finance.monthTransactions : finance.transactions;
    final filtered = base.where((t) {
      if (_typeFilter != null && t.type != _typeFilter) return false;
      if (_categoryFilter != null && t.categoryId != _categoryFilter) return false;
      if (_query.isNotEmpty) {
        final q = _query.toLowerCase();
        final catName = (catMap[t.categoryId]?.name ?? '').toLowerCase();
        if (!t.merchant.toLowerCase().contains(q) &&
            !t.note.toLowerCase().contains(q) &&
            !catName.contains(q)) {
          return false;
        }
      }
      return true;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: MunimBrandTitle(title: strings.navTransactions),
        actions: [
          Row(
            key: TourKeys.txImportActions,
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: 'Import Bank Excel/CSV',
                icon: const Icon(Icons.table_view_outlined),
                onPressed: () => context.push('/bank-import'),
              ),
              IconButton(
                tooltip: 'Pro: Scan Bank SMS',
                icon: const Icon(Icons.sms_outlined),
                onPressed: () => showSmsImportSheet(context),
              ),
            ],
          ),
          FilterChip(
            label: Text(_onlySelectedMonth
                ? Formatters.monthLabel(finance.selectedMonth)
                : 'All Time'),
            selected: _onlySelectedMonth,
            onSelected: (v) => setState(() => _onlySelectedMonth = v),
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: Column(
        children: [
          Padding(
            key: TourKeys.txSearch,
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                hintText: strings.searchHint,
              ),
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                FilterChip(
                  label: const Text('All'),
                  selected: _typeFilter == null,
                  onSelected: (_) => setState(() => _typeFilter = null),
                ),
                const SizedBox(width: 8),
                FilterChip(
                  label: Text(strings.expense),
                  selected: _typeFilter == TransactionType.expense,
                  onSelected: (_) => setState(() => _typeFilter = TransactionType.expense),
                ),
                const SizedBox(width: 8),
                FilterChip(
                  label: Text(strings.income),
                  selected: _typeFilter == TransactionType.income,
                  onSelected: (_) => setState(() => _typeFilter = TransactionType.income),
                ),
                const SizedBox(width: 8),
                ...finance.categories.map((cat) => Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: FilterChip(
                        label: Text(cat.name),
                        selected: _categoryFilter == cat.id,
                        onSelected: (sel) =>
                            setState(() => _categoryFilter = sel ? cat.id : null),
                      ),
                    )),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: Text(
                      'No matching transactions',
                      style: TextStyle(color: fColors.muted),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
                    itemCount: filtered.length,
                    itemBuilder: (context, i) {
                      final tx = filtered[i];
                      final cat = catMap[tx.categoryId];
                      final acc = accMap[tx.accountId];
                      final isInc = tx.type == TransactionType.income;
                      return Dismissible(
                        key: ValueKey(tx.id),
                        direction: DismissDirection.endToStart,
                        background: Container(
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.only(right: 20),
                          margin: const EdgeInsets.only(bottom: 8),
                          decoration: BoxDecoration(
                            color: AppColors.expense,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Icon(Icons.delete_outline, color: Colors.white),
                        ),
                        onDismissed: (_) =>
                            ref.read(financeProvider.notifier).deleteTransaction(tx.id),
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Card(
                            child: ListTile(
                              onTap: () => showAddTransactionSheet(context, existing: tx),
                              leading: CircleAvatar(
                                backgroundColor:
                                    (cat?.color ?? AppColors.primary).withValues(alpha: 0.14),
                                child: Icon(
                                  cat?.icon ?? Icons.category,
                                  color: cat?.color ?? AppColors.primary,
                                ),
                              ),
                              title: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      tx.merchant.isNotEmpty
                                          ? tx.merchant
                                          : (tx.note.isNotEmpty
                                              ? tx.note
                                              : (cat?.name ?? 'Transaction')),
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontWeight: FontWeight.w600),
                                    ),
                                  ),
                                  if (tx.isRecurring)
                                    const Padding(
                                      padding: EdgeInsets.only(left: 6),
                                      child: Icon(Icons.repeat, size: 15, color: AppColors.secondary),
                                    ),
                                ],
                              ),
                              subtitle: Text(
                                '${cat?.name ?? 'Other'} • ${acc?.name ?? ''} • ${Formatters.fullDate(tx.date)}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                              trailing: Text(
                                '${isInc ? '+' : '-'}${Formatters.currency(tx.amount)}',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: isInc ? fColors.income : fColors.expense,
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
