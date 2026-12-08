import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/services/accountant_engine.dart';
import '../../domain/models/finance_models.dart';
import '../../features/accounts/accounts_screen.dart';
import '../../features/transactions/add_transaction_sheet.dart';
import '../../providers/finance_provider.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import 'munim_logo.dart';

enum DrillTargetType {
  netWorth,
  account,
  income,
  expense,
  category,
  month,
  anomaly,
}

class DrillTarget {
  final DrillTargetType type;
  final String title;
  final String? accountId;
  final String? categoryId;
  final DateTime? month;
  final String? subtitle;

  const DrillTarget({
    required this.type,
    required this.title,
    this.accountId,
    this.categoryId,
    this.month,
    this.subtitle,
  });
}

Future<void> showDrillDownSheet(
  BuildContext context, {
  required DrillTarget target,
  VoidCallback? onSeeAllTransactions,
}) {
  HapticFeedback.selectionClick();
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => DrillDownSheet(
      target: target,
      onSeeAllTransactions: onSeeAllTransactions,
    ),
  );
}

class DrillDownSheet extends ConsumerWidget {
  const DrillDownSheet({
    super.key,
    required this.target,
    this.onSeeAllTransactions,
  });

  final DrillTarget target;
  final VoidCallback? onSeeAllTransactions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final finance = ref.watch(financeProvider);
    final fColors = Theme.of(context).extension<FinanceColors>()!;
    final catMap = finance.categoryMap;
    final accMap = finance.accountMap;

    // Filter matching transactions
    final List<TransactionItem> rows = _filterTransactions(finance);
    final AccountItem? targetAccount = target.accountId != null
        ? accMap[target.accountId]
        : null;

    double primaryTotal = 0;
    String comparisonText = '';
    if (target.type == DrillTargetType.netWorth) {
      primaryTotal = finance.netWorth;
      final assets = finance.accounts
          .where((a) => !a.isCreditCard)
          .fold<double>(0, (s, a) => s + finance.accountBalance(a));
      final dues = finance.accounts
          .where((a) => a.isCreditCard)
          .fold<double>(0, (s, a) => s + finance.accountBalance(a).abs());
      comparisonText =
          'Assets ${Formatters.compactCurrency(assets)} · Credit Dues ${Formatters.compactCurrency(dues)}';
    } else if (target.type == DrillTargetType.account && targetAccount != null) {
      primaryTotal = finance.accountBalance(targetAccount);
      comparisonText = '${targetAccount.kind} · ${rows.length} entries';
    } else if (target.type == DrillTargetType.income) {
      primaryTotal = finance.monthIncome;
      comparisonText = '${rows.length} income entries in ${Formatters.monthLabel(finance.selectedMonth)}';
    } else if (target.type == DrillTargetType.expense ||
        target.type == DrillTargetType.category) {
      primaryTotal = rows
          .where(AccountantEngine.isCountedExpense)
          .fold<double>(0, (s, t) => s + t.amount);
      if (target.type == DrillTargetType.expense && finance.prevMonthExpense > 0) {
        final diff = primaryTotal - finance.prevMonthExpense;
        final pct = (diff / finance.prevMonthExpense * 100).round();
        comparisonText =
            '${diff >= 0 ? '+' : ''}$pct% vs last month (${Formatters.compactCurrency(finance.prevMonthExpense)})';
      } else {
        comparisonText = '${rows.length} transactions in ${Formatters.monthLabel(finance.selectedMonth)}';
      }
    } else {
      primaryTotal = rows.fold<double>(
        0,
        (s, t) => s + (t.type == TransactionType.income ? t.amount : -t.amount),
      );
      comparisonText = target.subtitle ?? '${rows.length} matching entries';
    }

    // Mini category breakdown bar for visual context
    final catTotals = <String, double>{};
    for (final t in rows) {
      if (t.isTransfer) continue;
      catTotals[t.categoryId] = (catTotals[t.categoryId] ?? 0) + t.amount;
    }
    final topBreakdown = catTotals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final breakdownSum = topBreakdown.fold<double>(0, (s, e) => s + e.value);

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.86,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 10),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 12, 10),
            child: Row(
              children: [
                const MunimLogo(size: 28),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        target.title,
                        style: Theme.of(context)
                            .textTheme
                            .titleLarge
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      if (comparisonText.isNotEmpty)
                        Text(
                          comparisonText,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                    ],
                  ),
                ),
                if (targetAccount != null)
                  TextButton.icon(
                    onPressed: () {
                      Navigator.pop(context);
                      showAccountEditorSheet(context, existing: targetAccount);
                    },
                    icon: const Icon(Icons.edit_outlined, size: 16),
                    label: const Text('Edit'),
                  ),
                IconButton(
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    Formatters.currency(primaryTotal),
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: primaryTotal < 0 ? fColors.expense : AppColors.primary,
                        ),
                  ),
                  if (breakdownSum > 0 && topBreakdown.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: SizedBox(
                        height: 8,
                        child: Row(
                          children: topBreakdown.take(5).map((e) {
                            final cat = catMap[e.key];
                            final flex = ((e.value / breakdownSum) * 100).round().clamp(2, 100);
                            return Expanded(
                              flex: flex,
                              child: Container(
                                color: cat?.color ?? AppColors.primary,
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 12,
                      runSpacing: 4,
                      children: topBreakdown.take(4).map((e) {
                        final cat = catMap[e.key];
                        return Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CircleAvatar(
                              radius: 4,
                              backgroundColor: cat?.color ?? AppColors.primary,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              '${cat?.name ?? 'Other'}: ${Formatters.compactCurrency(e.value)}',
                              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                            ),
                          ],
                        );
                      }).toList(),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          if (target.type == DrillTargetType.netWorth)
            Flexible(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                shrinkWrap: true,
                children: finance.accounts.map((acc) {
                  final bal = finance.accountBalance(acc);
                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      onTap: () {
                        Navigator.pop(context);
                        showDrillDownSheet(
                          context,
                          target: DrillTarget(
                            type: DrillTargetType.account,
                            title: acc.name,
                            accountId: acc.id,
                          ),
                          onSeeAllTransactions: onSeeAllTransactions,
                        );
                      },
                      leading: CircleAvatar(
                        backgroundColor: Color(acc.colorValue).withValues(alpha: 0.14),
                        child: Icon(
                          acc.isCreditCard ? Icons.credit_card : Icons.account_balance_wallet_outlined,
                          color: Color(acc.colorValue),
                          size: 18,
                        ),
                      ),
                      title: Text(acc.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text(acc.kind),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            Formatters.currency(bal),
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: bal < 0 ? fColors.expense : fColors.income,
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(Icons.chevron_right, size: 18),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
            )
          else
            Flexible(
              child: rows.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(28),
                      child: Text(
                        'No matching entries yet.',
                        style: TextStyle(color: fColors.muted),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                      shrinkWrap: true,
                      itemCount: rows.take(20).length,
                      itemBuilder: (ctx, i) {
                        final tx = rows[i];
                        final cat = catMap[tx.categoryId];
                        final isInc = tx.type == TransactionType.income;
                        return Dismissible(
                          key: ValueKey('drill_${tx.id}'),
                          direction: DismissDirection.endToStart,
                          background: Container(
                            alignment: Alignment.centerRight,
                            padding: const EdgeInsets.only(right: 18),
                            margin: const EdgeInsets.only(bottom: 8),
                            decoration: BoxDecoration(
                              color: AppColors.expense,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: const Icon(Icons.delete_outline, color: Colors.white),
                          ),
                          onDismissed: (_) =>
                              ref.read(financeProvider.notifier).deleteTransaction(tx.id),
                          child: Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            child: ListTile(
                              onTap: () {
                                Navigator.pop(context);
                                showAddTransactionSheet(context, existing: tx);
                              },
                              leading: CircleAvatar(
                                backgroundColor: (cat?.color ?? AppColors.primary).withValues(alpha: 0.14),
                                child: Icon(
                                  cat?.icon ?? Icons.category,
                                  color: cat?.color ?? AppColors.primary,
                                  size: 18,
                                ),
                              ),
                              title: Text(
                                tx.merchant.isNotEmpty
                                    ? tx.merchant
                                    : (tx.note.isNotEmpty ? tx.note : (cat?.name ?? 'Transaction')),
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontWeight: FontWeight.w600),
                              ),
                              subtitle: Text(
                                '${cat?.name ?? 'Other'} • ${Formatters.shortDate(tx.date)}',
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
                        );
                      },
                    ),
            ),
          if (onSeeAllTransactions != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 16),
              child: OutlinedButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  onSeeAllTransactions!();
                },
                icon: const Icon(Icons.list_alt_rounded, size: 18),
                label: const Text('See All Transactions'),
              ),
            ),
        ],
      ),
    );
  }

  List<TransactionItem> _filterTransactions(FinanceState finance) {
    switch (target.type) {
      case DrillTargetType.netWorth:
        return finance.monthTransactions;
      case DrillTargetType.account:
        return finance.transactions
            .where((t) =>
                t.accountId == target.accountId ||
                t.transferAccountId == target.accountId)
            .toList();
      case DrillTargetType.income:
        return finance.monthTransactions
            .where(AccountantEngine.isCountedIncome)
            .toList();
      case DrillTargetType.expense:
        return finance.monthTransactions
            .where(AccountantEngine.isCountedExpense)
            .toList();
      case DrillTargetType.category:
        return finance.monthTransactions
            .where((t) =>
                t.categoryId == target.categoryId &&
                AccountantEngine.isCountedExpense(t))
            .toList();
      case DrillTargetType.month:
        final m = target.month ?? finance.selectedMonth;
        return finance.scopedTransactions
            .where((t) => t.date.year == m.year && t.date.month == m.month)
            .toList();
      case DrillTargetType.anomaly:
        return finance.monthTransactions
            .where((t) => AccountantEngine.isCountedExpense(t))
            .toList();
    }
  }
}
