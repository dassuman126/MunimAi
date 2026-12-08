import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_theme.dart';
import '../../core/tour/tour_controller.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/munim_logo.dart';
import '../../domain/models/finance_models.dart';
import '../../providers/finance_provider.dart';
import '../../providers/settings_provider.dart';

class BudgetsScreen extends ConsumerWidget {
  const BudgetsScreen({super.key});

  Future<void> _showAddOrEditBudget(
    BuildContext context,
    WidgetRef ref, {
    CategoryItem? category,
    double? currentLimit,
  }) async {
    final finance = ref.read(financeProvider);
    final expenseCats =
        finance.categories.where((c) => c.type == TransactionType.expense).toList();
    if (expenseCats.isEmpty && category == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No expense categories available yet.')),
      );
      return;
    }
    String selectedCatId = category?.id ?? expenseCats.first.id;
    final ctrl = TextEditingController(
      text: currentLimit != null ? currentLimit.toStringAsFixed(0) : '',
    );

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) => AlertDialog(
          title: Text(category == null ? 'Set Category Budget' : 'Edit ${category.name} Budget'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (category == null)
                DropdownButtonFormField<String>(
                  initialValue: selectedCatId,
                  decoration: const InputDecoration(labelText: 'Category'),
                  items: expenseCats
                      .map((c) => DropdownMenuItem(value: c.id, child: Text(c.name)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDialog(() => selectedCatId = v);
                  },
                ),
              const SizedBox(height: 12),
              TextField(
                controller: ctrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  prefixText: '₹ ',
                  labelText: 'Monthly Limit',
                  hintText: '5000',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );

    final parsed = double.tryParse(ctrl.text.trim());
    ctrl.dispose();

    if (ok == true) {
      if (parsed != null && parsed > 0) {
        await ref.read(financeProvider.notifier).saveBudget(selectedCatId, parsed);
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final finance = ref.watch(financeProvider);
    final strings = ref.watch(stringsProvider);
    final fColors = Theme.of(context).extension<FinanceColors>()!;
    final budgets = finance.currentMonthBudgets;
    final catMap = finance.categoryMap;
    final spend = finance.monthCategorySpend;

    final totalBudget = budgets.fold(0.0, (s, b) => s + b.limitAmount);
    final totalBudgetSpent = budgets.fold(
      0.0,
      (s, b) => s + (spend[b.categoryId] ?? 0),
    );
    final overallRatio = totalBudget > 0 ? (totalBudgetSpent / totalBudget).clamp(0.0, 1.0) : 0.0;

    return Scaffold(
      appBar: AppBar(
        title: MunimBrandTitle(title: strings.monthlyBudgets),
        actions: [
          IconButton(
            key: TourKeys.budgetAddBtn,
            tooltip: 'Add Budget',
            icon: const Icon(Icons.add_circle_outline),
            onPressed: () => _showAddOrEditBudget(context, ref),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
        children: [
          Card(
            key: TourKeys.budgetSummary,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    Formatters.monthLabel(finance.selectedMonth),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${Formatters.currency(totalBudgetSpent)} spent',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                      Text(
                        'of ${Formatters.currency(totalBudget)}',
                        style: TextStyle(color: fColors.muted, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: LinearProgressIndicator(
                      value: overallRatio,
                      minHeight: 10,
                      color: overallRatio >= 1.0
                          ? fColors.expense
                          : overallRatio >= 0.8
                              ? fColors.warning
                              : AppColors.primary,
                      backgroundColor: AppColors.primary.withValues(alpha: 0.12),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (budgets.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    const Icon(Icons.pie_chart_outline, size: 40, color: AppColors.primary),
                    const SizedBox(height: 10),
                    const Text('No category budgets set for this month.'),
                    const SizedBox(height: 10),
                    ElevatedButton(
                      onPressed: () => _showAddOrEditBudget(context, ref),
                      child: const Text('Create First Budget'),
                    ),
                  ],
                ),
              ),
            )
          else
            ...budgets.map((b) {
              final cat = catMap[b.categoryId];
              final used = spend[b.categoryId] ?? 0;
              final pct = b.limitAmount > 0 ? (used / b.limitAmount * 100).round() : 0;
              final ratio = b.limitAmount > 0 ? (used / b.limitAmount).clamp(0.0, 1.0) : 0.0;
              final barColor = pct >= 100
                  ? fColors.expense
                  : pct >= 80
                      ? fColors.warning
                      : AppColors.primary;

              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Card(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () => _showAddOrEditBudget(
                      context,
                      ref,
                      category: cat,
                      currentLimit: b.limitAmount,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              CircleAvatar(
                                backgroundColor:
                                    (cat?.color ?? AppColors.primary).withValues(alpha: 0.14),
                                child: Icon(
                                  cat?.icon ?? Icons.category,
                                  color: cat?.color ?? AppColors.primary,
                                  size: 20,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      cat?.name ?? 'Category',
                                      style: const TextStyle(fontWeight: FontWeight.w700),
                                    ),
                                    Text(
                                      '${Formatters.currency(used)} / ${Formatters.currency(b.limitAmount)}',
                                      style: Theme.of(context).textTheme.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: barColor.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  '$pct%',
                                  style: TextStyle(
                                    color: barColor,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.delete_outline, size: 18),
                                onPressed: () =>
                                    ref.read(financeProvider.notifier).deleteBudget(b.id),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: LinearProgressIndicator(
                              value: ratio,
                              minHeight: 8,
                              color: barColor,
                              backgroundColor: barColor.withValues(alpha: 0.12),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}
