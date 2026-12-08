import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_theme.dart';
import '../../core/tour/tour_controller.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/munim_logo.dart';
import '../../domain/models/finance_models.dart';
import '../../providers/finance_provider.dart';
import '../../providers/settings_provider.dart';

class AccountantHubScreen extends ConsumerWidget {
  const AccountantHubScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final finance = ref.watch(financeProvider);
    final settings = ref.watch(settingsProvider);
    final fColors = Theme.of(context).extension<FinanceColors>()!;

    final safe = finance.safeToSpend;
    final forecast = finance.cashFlowForecast;
    final bills = finance.billCalendar;
    final close = finance.monthlyClose;
    final leaks = finance.leakFindings;
    final recon = finance.reconciliationReport;

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const MunimBrandTitle(title: 'Accountant Hub'),
          bottom: TabBar(
            key: TourKeys.hubTabs,
            tabs: const [
              Tab(text: 'Forecast & Bills'),
              Tab(text: 'Monthly Close & Leaks'),
              Tab(text: 'Reconcile'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            // TAB 1: Safe-to-Spend, Forecast & Bill Calendar
            ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Safe to Spend Today',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            Text(
                              '${safe.daysRemaining} days left',
                              style: TextStyle(fontSize: 12, color: fColors.muted),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${Formatters.currency(safe.safePerDay)} / day',
                          style: Theme.of(context).textTheme.displaySmall?.copyWith(
                                color: AppColors.primary,
                              ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Liquid Balance (${Formatters.currency(safe.liquidBalance)}) − Upcoming Bills (${Formatters.currency(safe.upcomingBillsTotal)}) = ${Formatters.currency(safe.safeTotal)} free cash',
                          style: TextStyle(fontSize: 12, color: fColors.muted),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '30-Day Cash Flow Forecast',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            if (!settings.isPro)
                              Chip(
                                label: const Text('Pro', style: TextStyle(fontSize: 11)),
                                backgroundColor: AppColors.secondary.withValues(alpha: 0.14),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        if (!settings.isPro) ...[
                          Text(
                            'Upgrade to Pro to unlock 30-day cash-flow shortfall alerts and daily balance trajectory.',
                            style: TextStyle(color: fColors.muted, fontSize: 13),
                          ),
                          const SizedBox(height: 10),
                          OutlinedButton(
                            onPressed: () => ref
                                .read(settingsProvider.notifier)
                                .setTier(SubscriptionTier.proHosted),
                            child: const Text('Preview Pro Forecast'),
                          ),
                        ] else ...[
                          for (final w in forecast.warnings)
                            Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: fColors.warning.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                children: [
                                  Icon(Icons.warning_amber_rounded, color: fColors.warning, size: 18),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(w, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                                  ),
                                ],
                              ),
                            ),
                          SizedBox(
                            height: 170,
                            child: LineChart(
                              LineChartData(
                                gridData: const FlGridData(show: false),
                                titlesData: const FlTitlesData(show: false),
                                borderData: FlBorderData(show: false),
                                lineBarsData: [
                                  LineChartBarData(
                                    isCurved: true,
                                    color: forecast.shortfallDate != null
                                        ? AppColors.expense
                                        : AppColors.primary,
                                    barWidth: 3,
                                    dotData: const FlDotData(show: false),
                                    belowBarData: BarAreaData(
                                      show: true,
                                      color: (forecast.shortfallDate != null
                                              ? AppColors.expense
                                              : AppColors.primary)
                                          .withValues(alpha: 0.12),
                                    ),
                                    spots: [
                                      for (int i = 0; i < forecast.days.length; i++)
                                        FlSpot(i.toDouble(), forecast.days[i].projectedBalance),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                          Text(
                            '30-day minimum projected balance: ${Formatters.currency(forecast.minProjectedBalance)}',
                            style: TextStyle(fontSize: 12, color: fColors.muted),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text('Bill Calendar (Cards, EMIs & Subscriptions)',
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                if (bills.isEmpty)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        'No recurring bills scheduled yet. Mark an expense or EMI as recurring when adding it.',
                        style: TextStyle(color: fColors.muted),
                      ),
                    ),
                  )
                else
                  ...bills.map((b) {
                    final dueLabel = b.daysUntil < 0
                        ? 'Overdue by ${b.daysUntil.abs()}d'
                        : (b.daysUntil == 0 ? 'Due Today' : 'In ${b.daysUntil}d');
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Card(
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: (b.isPaidThisMonth
                                    ? AppColors.income
                                    : AppColors.secondary)
                                .withValues(alpha: 0.14),
                            child: Icon(
                              b.isPaidThisMonth ? Icons.check : Icons.calendar_month,
                              color: b.isPaidThisMonth
                                  ? AppColors.income
                                  : AppColors.secondary,
                            ),
                          ),
                          title: Text(b.rule.title,
                              style: const TextStyle(fontWeight: FontWeight.w600)),
                          subtitle: Text(
                            '${Formatters.shortDate(b.rule.nextDueDate)} • $dueLabel • ${b.rule.interval.name.toUpperCase()}',
                            style: TextStyle(fontSize: 12, color: fColors.muted),
                          ),
                          trailing: b.isPaidThisMonth
                              ? const Chip(label: Text('Paid', style: TextStyle(fontSize: 11)))
                              : TextButton(
                                  onPressed: () => ref
                                      .read(financeProvider.notifier)
                                      .logRecurringNow(b.rule),
                                  child: Text('Pay ${Formatters.compactCurrency(b.rule.amount)}'),
                                ),
                        ),
                      ),
                    );
                  }),
              ],
            ),

            // TAB 2: Monthly Close & Leak Finder
            ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Monthly Close · ${close.monthLabel}',
                            style: Theme.of(context).textTheme.titleMedium),
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('Income: ${Formatters.currency(close.income)}'),
                            Text('Expense: ${Formatters.currency(close.expense)}'),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Savings Rate: ${close.savingsRate.toStringAsFixed(1)}% • Change vs last month: ${close.expenseDelta >= 0 ? '+' : '-'}${Formatters.currency(close.expenseDelta.abs())}',
                          style: TextStyle(fontSize: 12, color: fColors.muted),
                        ),
                        if (close.topMovers.isNotEmpty) ...[
                          const Divider(height: 20),
                          const Text('What Changed',
                              style: TextStyle(fontWeight: FontWeight.w700)),
                          const SizedBox(height: 6),
                          for (final m in close.topMovers)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Text('• $m', style: const TextStyle(fontSize: 13)),
                            ),
                        ],
                        const Divider(height: 20),
                        const Text('3 Recommended Next Actions',
                            style: TextStyle(fontWeight: FontWeight.w700)),
                        const SizedBox(height: 6),
                        for (int i = 0; i < close.threeActions.length; i++)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Text(
                              '${i + 1}. ${close.threeActions[i]}',
                              style: const TextStyle(fontSize: 13),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text('Leak Finder (Fees, Price Rises & Subscriptions)',
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                if (leaks.isEmpty)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        'No bank penalties, silent subscription price jumps, or leaks detected.',
                        style: TextStyle(color: fColors.muted),
                      ),
                    ),
                  )
                else
                  ...leaks.map((l) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Card(
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor: fColors.warning.withValues(alpha: 0.14),
                              child: Icon(Icons.water_drop_outlined, color: fColors.warning),
                            ),
                            title: Text(l.title,
                                style: const TextStyle(fontWeight: FontWeight.w600)),
                            subtitle: Text(l.detail),
                            trailing: Text(
                              '${Formatters.compactCurrency(l.annualImpact)}/yr',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: fColors.expense,
                              ),
                            ),
                          ),
                        ),
                      )),
              ],
            ),

            // TAB 3: Reconciliation, Transfers & Category Learning
            ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Books Accuracy Summary',
                            style: Theme.of(context).textTheme.titleMedium),
                        const SizedBox(height: 8),
                        Text(
                          '• Marked Self-Transfers / Card Payments: ${recon.transferCount}\n'
                          '• Potential Duplicate Entries: ${recon.duplicateCandidates.length}\n'
                          '• Unmarked Transfer Candidates: ${recon.possibleTransfers.length}\n'
                          '• Auto-Learned Merchant Categories: ${finance.learnedCategoryRules.length}',
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text('Potential Duplicate Entries',
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 6),
                if (recon.duplicateCandidates.isEmpty)
                  Text('No duplicates found.', style: TextStyle(color: fColors.muted))
                else
                  ...recon.duplicateCandidates.map((t) => Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          title: Text(t.merchant.isNotEmpty ? t.merchant : t.note),
                          subtitle: Text(
                            '${Formatters.shortDate(t.date)} • ${Formatters.currency(t.amount)}',
                          ),
                          trailing: TextButton(
                            onPressed: () => ref
                                .read(financeProvider.notifier)
                                .deleteTransaction(t.id),
                            child: const Text('Remove Dup',
                                style: TextStyle(color: AppColors.expense)),
                          ),
                        ),
                      )),
                const SizedBox(height: 14),
                Text('Detected Self-Transfers & Card Payments',
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 6),
                if (recon.possibleTransfers.isEmpty)
                  Text('No unmarked transfer pairs detected.',
                      style: TextStyle(color: fColors.muted))
                else
                  ...recon.possibleTransfers.map((t) => Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          title: Text(t.merchant.isNotEmpty ? t.merchant : t.note),
                          subtitle: Text(
                            '${Formatters.shortDate(t.date)} • ${Formatters.currency(t.amount)}',
                          ),
                          trailing: OutlinedButton(
                            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 36)),
                            onPressed: () => ref
                                .read(financeProvider.notifier)
                                .markAsTransfer(t, isTransfer: true),
                            child: const Text('Mark Transfer'),
                          ),
                        ),
                      )),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
