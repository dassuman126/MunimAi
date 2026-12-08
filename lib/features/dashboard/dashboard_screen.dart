import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/tour/tour_controller.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/drill_down_sheet.dart';
import '../../core/widgets/munim_logo.dart';
import '../../domain/models/finance_models.dart';
import '../../providers/auth_provider.dart';
import '../../providers/finance_provider.dart';
import '../../providers/settings_provider.dart';
import '../accounts/accounts_screen.dart';
import '../import/sms_import_sheet.dart';
import '../transactions/add_transaction_sheet.dart';

class DashboardScreen extends ConsumerWidget {
  final VoidCallback onOpenAiTab;
  final VoidCallback onOpenTransactionsTab;

  const DashboardScreen({
    super.key,
    required this.onOpenAiTab,
    required this.onOpenTransactionsTab,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final finance = ref.watch(financeProvider);
    final auth = ref.watch(authProvider);
    final settings = ref.watch(settingsProvider);
    final strings = ref.watch(stringsProvider);
    final fColors = Theme.of(context).extension<FinanceColors>()!;

    if (finance.isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final savings = finance.monthIncome - finance.monthExpense;
    final safe = finance.safeToSpend;
    final forecast = finance.cashFlowForecast;
    final catMap = finance.categoryMap;
    final catSpendEntries = finance.monthCategorySpend.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final heatmap = finance.dailySpendHeatmap;
    final anomalies = finance.anomalyAlerts;

    return Scaffold(
      appBar: AppBar(
        title: const MunimBrandTitle(title: 'MunimAI'),
        actions: [
          Row(
            key: TourKeys.topBarActions,
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                children: [
                  IconButton(
                    tooltip: 'Notifications',
                    icon: const Icon(Icons.notifications_outlined),
                    onPressed: () => context.push('/notifications'),
                  ),
                  if (auth.unreadNotifications > 0)
                    Positioned(
                      right: 8,
                      top: 8,
                      child: CircleAvatar(
                        radius: 8,
                        backgroundColor: AppColors.expense,
                        child: Text(
                          '${auth.unreadNotifications}',
                          style: const TextStyle(fontSize: 10, color: Colors.white),
                        ),
                      ),
                    ),
                ],
              ),
              IconButton(
                tooltip: strings.analytics,
                icon: const Icon(Icons.insights_rounded),
                onPressed: () => context.push('/analytics'),
              ),
              IconButton(
                tooltip: strings.settings,
                icon: const Icon(Icons.settings_outlined),
                onPressed: () => context.push('/settings'),
              ),
            ],
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.read(financeProvider.notifier).refresh(),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
          children: [
            // Month switcher
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  Formatters.monthLabel(finance.selectedMonth),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.chevron_left),
                      onPressed: () {
                        final m = finance.selectedMonth;
                        ref.read(financeProvider.notifier).setSelectedMonth(
                              DateTime(m.year, m.month - 1, 1),
                            );
                      },
                    ),
                    IconButton(
                      icon: const Icon(Icons.chevron_right),
                      onPressed: () {
                        final m = finance.selectedMonth;
                        ref.read(financeProvider.notifier).setSelectedMonth(
                              DateTime(m.year, m.month + 1, 1),
                            );
                      },
                    ),
                  ],
                ),
              ],
            ),

            // Ledger Space Switcher (All / Personal / Family / Business)
            SingleChildScrollView(
              key: TourKeys.spaceSwitcher,
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final s in [
                    ('all', 'All Spaces'),
                    ('personal', 'Personal'),
                    ('family', 'Family Ledger'),
                    ('business', 'Business'),
                  ])
                    Padding(
                      padding: const EdgeInsets.only(right: 8, bottom: 8),
                      child: ChoiceChip(
                        label: Text(s.$2),
                        selected: finance.activeScope == s.$1,
                        onSelected: (_) =>
                            ref.read(financeProvider.notifier).setLedgerScope(s.$1),
                      ),
                    ),
                ],
              ),
            ),

            if (!settings.tourCompleted) ...[
              Card(
                color: AppColors.primary.withValues(alpha: 0.08),
                child: ListTile(
                  leading: const MunimLogo(size: 34),
                  title: const Text(
                    'New here? Take the Interactive Tour',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                  subtitle: const Text(
                    'Step-by-step finger guide across every page & button.',
                    style: TextStyle(fontSize: 12),
                  ),
                  trailing: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size(74, 36),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                    ),
                    onPressed: () => ref.read(tourProvider.notifier).start(),
                    child: const Text('Start', style: TextStyle(fontSize: 13)),
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],

            // Net worth & Monthly clickable hero card
            Card(
              key: TourKeys.netWorthCard,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    InkWell(
                      onTap: () => showDrillDownSheet(
                        context,
                        target: const DrillTarget(
                          type: DrillTargetType.netWorth,
                          title: 'Net Worth Breakdown',
                        ),
                        onSeeAllTransactions: onOpenTransactionsTab,
                      ),
                      borderRadius: BorderRadius.circular(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(strings.netWorth,
                                  style: Theme.of(context).textTheme.bodySmall),
                              Icon(Icons.chevron_right_rounded,
                                  size: 18, color: fColors.muted),
                            ],
                          ),
                          const SizedBox(height: 4),
                          TweenAnimationBuilder<double>(
                            tween: Tween<double>(end: finance.netWorth),
                            duration: const Duration(milliseconds: 450),
                            curve: Curves.easeOutCubic,
                            builder: (_, val, _) => Text(
                              Formatters.currency(val),
                              style: Theme.of(context).textTheme.displaySmall,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        _MetricPill(
                          label: strings.income,
                          value: Formatters.compactCurrency(finance.monthIncome),
                          color: fColors.income,
                          icon: Icons.arrow_downward_rounded,
                          onTap: () => showDrillDownSheet(
                            context,
                            target: DrillTarget(
                              type: DrillTargetType.income,
                              title: '${strings.income} · ${Formatters.monthLabel(finance.selectedMonth)}',
                            ),
                            onSeeAllTransactions: onOpenTransactionsTab,
                          ),
                        ),
                        const SizedBox(width: 8),
                        _MetricPill(
                          label: strings.expense,
                          value: Formatters.compactCurrency(finance.monthExpense),
                          color: fColors.expense,
                          icon: Icons.arrow_upward_rounded,
                          onTap: () => showDrillDownSheet(
                            context,
                            target: DrillTarget(
                              type: DrillTargetType.expense,
                              title: '${strings.expense} · ${Formatters.monthLabel(finance.selectedMonth)}',
                            ),
                            onSeeAllTransactions: onOpenTransactionsTab,
                          ),
                        ),
                        const SizedBox(width: 8),
                        _MetricPill(
                          label: strings.savings,
                          value: Formatters.compactCurrency(savings),
                          color: savings >= 0 ? AppColors.primary : fColors.expense,
                          icon: Icons.savings_outlined,
                          onTap: () => showDrillDownSheet(
                            context,
                            target: DrillTarget(
                              type: DrillTargetType.month,
                              title: 'Monthly Ledger',
                              month: finance.selectedMonth,
                              subtitle: 'Income minus expenses for ${Formatters.monthLabel(finance.selectedMonth)}',
                            ),
                            onSeeAllTransactions: onOpenTransactionsTab,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    InkWell(
                      key: TourKeys.safeToSpend,
                      onTap: () => context.push('/accountant-hub'),
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Safe to Spend Today',
                                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                                ),
                                Text(
                                  '${Formatters.currency(safe.safePerDay)}/day (${safe.daysRemaining}d left)',
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.primary,
                                  ),
                                ),
                              ],
                            ),
                            const Row(
                              children: [
                                Text('Forecast & Bills', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                                SizedBox(width: 4),
                                Icon(Icons.arrow_forward_ios, size: 12),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (forecast.warnings.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        '⚠️ ${forecast.warnings.first}',
                        style: TextStyle(fontSize: 12, color: fColors.warning, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),

            // Multi-account strip header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Bank, UPI, Cash & Cards',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                TextButton.icon(
                  onPressed: () => context.push('/accounts'),
                  icon: const Icon(Icons.account_balance_wallet_outlined, size: 17),
                  label: const Text('Add / Manage'),
                ),
              ],
            ),
            const SizedBox(height: 4),

            // Multi-account strip
            SizedBox(
              key: TourKeys.accountsStrip,
              height: 82,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: finance.accounts.length + 1,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (context, i) {
                  if (i == finance.accounts.length) {
                    return InkWell(
                      onTap: () => showAccountEditorSheet(context),
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        width: 120,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: AppColors.primary.withValues(alpha: 0.35),
                          ),
                        ),
                        child: const Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.add_circle_outline, color: AppColors.primary),
                            SizedBox(height: 4),
                            Text(
                              'Add Account',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }
                  final acc = finance.accounts[i];
                  final bal = finance.accountBalance(acc);
                  return InkWell(
                    onTap: () => showDrillDownSheet(
                      context,
                      target: DrillTarget(
                        type: DrillTargetType.account,
                        title: acc.name,
                        accountId: acc.id,
                      ),
                      onSeeAllTransactions: onOpenTransactionsTab,
                    ),
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      width: 162,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: Theme.of(context).cardTheme.color,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: Theme.of(context).dividerTheme.color ?? Colors.black12,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Row(
                            children: [
                              CircleAvatar(
                                radius: 5,
                                backgroundColor: Color(acc.colorValue),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  acc.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ),
                              Icon(Icons.chevron_right_rounded, size: 14, color: fColors.muted),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            Formatters.currency(bal),
                            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                          Text(
                            acc.kind,
                            style: TextStyle(fontSize: 10, color: fColors.muted),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 12),

            // Quick Smart Tools strip
            SingleChildScrollView(
              key: TourKeys.quickTools,
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  ActionChip(
                    avatar: const Icon(Icons.account_balance_outlined, size: 17, color: AppColors.primary),
                    label: const Text('Accountant Hub'),
                    onPressed: () => context.push('/accountant-hub'),
                  ),
                  const SizedBox(width: 8),
                  ActionChip(
                    avatar: const Icon(Icons.calculate_outlined, size: 17, color: AppColors.secondary),
                    label: const Text('Wealth, Debt & Tax'),
                    onPressed: () => context.push('/wealth-tax'),
                  ),
                  const SizedBox(width: 8),
                  ActionChip(
                    avatar: const Icon(Icons.mic_rounded, size: 17, color: AppColors.secondary),
                    label: const Text('Voice AI'),
                    onPressed: onOpenAiTab,
                  ),
                  const SizedBox(width: 8),
                  ActionChip(
                    avatar: const Icon(Icons.table_view_outlined, size: 17, color: AppColors.primary),
                    label: const Text('Bank Excel / PDF'),
                    onPressed: () => context.push('/bank-import'),
                  ),
                  const SizedBox(width: 8),
                  ActionChip(
                    avatar: const Icon(Icons.sms_outlined, size: 17, color: AppColors.secondary),
                    label: const Text('Pro: SMS Paste'),
                    onPressed: () => showSmsImportSheet(context),
                  ),
                  const SizedBox(width: 8),
                  ActionChip(
                    avatar: const Icon(Icons.document_scanner_outlined, size: 17, color: AppColors.primary),
                    label: const Text('Pro: Scan Bill'),
                    onPressed: () => showAddTransactionSheet(context),
                  ),
                  const SizedBox(width: 8),
                  ActionChip(
                    avatar: const Icon(Icons.explore_outlined, size: 17, color: AppColors.secondary),
                    label: const Text('Live Tour'),
                    onPressed: () => context.push('/tour'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Reusable AI Insight Card
            AiInsightCard(
              message: finance.topAiInsight,
              onTap: onOpenAiTab,
            ),
            const SizedBox(height: 16),

            // Anomaly / Cashflow alert strip
            if (anomalies.isNotEmpty || finance.monthExpense > 0) ...[
              Card(
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () => showDrillDownSheet(
                    context,
                    target: DrillTarget(
                      type: DrillTargetType.anomaly,
                      title: 'Cash-Flow & Spending Check',
                      subtitle: anomalies.isNotEmpty
                          ? anomalies.first
                          : 'Expenses this month',
                    ),
                    onSeeAllTransactions: onOpenTransactionsTab,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.radar_rounded, color: AppColors.secondary, size: 20),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Cash-Flow & Anomaly Radar',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                            ),
                            Icon(Icons.chevron_right_rounded, size: 18, color: fColors.muted),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Projected month-end expense: ${Formatters.currency(finance.projectedMonthEndExpense)}',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        for (final a in anomalies) ...[
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Icon(Icons.warning_amber_rounded, color: fColors.warning, size: 18),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  a,
                                  style: TextStyle(color: fColors.warning, fontSize: 13),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],

            // Clickable Category Pie Chart
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(strings.categorySpend, style: Theme.of(context).textTheme.titleMedium),
                        Text('Tap slice ›', style: TextStyle(fontSize: 11, color: fColors.muted)),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (catSpendEntries.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 24),
                        child: Center(
                          child: Text(
                            'No expenses this month yet.',
                            style: TextStyle(color: fColors.muted),
                          ),
                        ),
                      )
                    else
                      Row(
                        children: [
                          SizedBox(
                            width: 140,
                            height: 140,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                PieChart(
                                  PieChartData(
                                    sectionsSpace: 2,
                                    centerSpaceRadius: 36,
                                    pieTouchData: PieTouchData(
                                      touchCallback: (event, res) {
                                        if (event is FlTapUpEvent &&
                                            res?.touchedSection != null) {
                                          final idx = res!.touchedSection!.touchedSectionIndex;
                                          if (idx >= 0 && idx < catSpendEntries.take(6).length) {
                                            final entry = catSpendEntries[idx];
                                            final cat = catMap[entry.key];
                                            showDrillDownSheet(
                                              context,
                                              target: DrillTarget(
                                                type: DrillTargetType.category,
                                                title: cat?.name ?? 'Category',
                                                categoryId: entry.key,
                                              ),
                                              onSeeAllTransactions: onOpenTransactionsTab,
                                            );
                                          }
                                        }
                                      },
                                    ),
                                    sections: List.generate(
                                      catSpendEntries.take(6).length,
                                      (idx) {
                                        final entry = catSpendEntries[idx];
                                        final cat = catMap[entry.key];
                                        final color = cat?.color ??
                                            AppColors.chart[idx % AppColors.chart.length];
                                        return PieChartSectionData(
                                          value: entry.value,
                                          color: color,
                                          radius: 26,
                                          showTitle: false,
                                        );
                                      },
                                    ),
                                  ),
                                ),
                                InkWell(
                                  onTap: () => showDrillDownSheet(
                                    context,
                                    target: DrillTarget(
                                      type: DrillTargetType.expense,
                                      title: '${strings.expense} · ${Formatters.monthLabel(finance.selectedMonth)}',
                                    ),
                                    onSeeAllTransactions: onOpenTransactionsTab,
                                  ),
                                  borderRadius: BorderRadius.circular(30),
                                  child: Padding(
                                    padding: const EdgeInsets.all(6),
                                    child: Text(
                                      Formatters.compactCurrency(finance.monthExpense),
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              children: catSpendEntries.take(5).map((entry) {
                                final cat = catMap[entry.key];
                                final pct = finance.monthExpense > 0
                                    ? (entry.value / finance.monthExpense * 100).round()
                                    : 0;
                                return InkWell(
                                  onTap: () => showDrillDownSheet(
                                    context,
                                    target: DrillTarget(
                                      type: DrillTargetType.category,
                                      title: cat?.name ?? 'Category',
                                      categoryId: entry.key,
                                    ),
                                    onSeeAllTransactions: onOpenTransactionsTab,
                                  ),
                                  borderRadius: BorderRadius.circular(8),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 4),
                                    child: Row(
                                      children: [
                                        CircleAvatar(
                                          radius: 5,
                                          backgroundColor: cat?.color ?? AppColors.primary,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            cat?.name ?? 'Other',
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(fontSize: 13),
                                          ),
                                        ),
                                        Text(
                                          '$pct% ›',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w600,
                                            color: fColors.muted,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // 6-Month Trend LineChart (clickable)
            Card(
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () => showDrillDownSheet(
                  context,
                  target: DrillTarget(
                    type: DrillTargetType.month,
                    title: Formatters.monthLabel(finance.selectedMonth),
                    month: finance.selectedMonth,
                    subtitle: 'Transactions in ${Formatters.monthLabel(finance.selectedMonth)}',
                  ),
                  onSeeAllTransactions: onOpenTransactionsTab,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(strings.sixMonthTrend, style: Theme.of(context).textTheme.titleMedium),
                          Row(
                            children: [
                              _LegendDot(color: fColors.income, label: 'In'),
                              const SizedBox(width: 10),
                              _LegendDot(color: fColors.expense, label: 'Out'),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        height: 160,
                        child: _SixMonthChart(points: finance.sixMonthTrend),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Daily Spend Heatmap (28 days)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(strings.dailyHeatmap, style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 10),
                    _SpendHeatmap(dailySpend: heatmap),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Recent Transactions
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(strings.recentTransactions, style: Theme.of(context).textTheme.titleMedium),
                TextButton(
                  onPressed: onOpenTransactionsTab,
                  child: const Text('See all'),
                ),
              ],
            ),
            if (finance.monthTransactions.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      const MunimLogo(size: 42),
                      const SizedBox(height: 8),
                      const Text('No transactions recorded for this month.'),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: () => showAddTransactionSheet(context),
                        child: const Text('Add First Transaction'),
                      ),
                    ],
                  ),
                ),
              )
            else
              ...finance.monthTransactions.take(6).map((tx) {
                final cat = catMap[tx.categoryId];
                final isInc = tx.type == TransactionType.income;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Card(
                    child: ListTile(
                      onTap: () => showAddTransactionSheet(context, existing: tx),
                      leading: CircleAvatar(
                        backgroundColor: (cat?.color ?? AppColors.primary).withValues(alpha: 0.14),
                        child: Icon(
                          cat?.icon ?? Icons.category,
                          color: cat?.color ?? AppColors.primary,
                          size: 20,
                        ),
                      ),
                      title: Text(
                        tx.merchant.isNotEmpty
                            ? tx.merchant
                            : (tx.note.isNotEmpty ? tx.note : (cat?.name ?? 'Transaction')),
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        '${cat?.name ?? 'Other'} • ${Formatters.shortDate(tx.date)} • ${tx.paymentMode.name.toUpperCase()}',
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
              }),
          ],
        ),
      ),
    );
  }
}

class _MetricPill extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  final IconData icon;
  final VoidCallback? onTap;

  const _MetricPill({
    required this.label,
    required this.value,
    required this.color,
    required this.icon,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 13, color: color),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      label,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.w600),
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, size: 13, color: color),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                value,
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: color),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;
  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        CircleAvatar(radius: 4, backgroundColor: color),
        const SizedBox(width: 4),
        Text(label, style: const TextStyle(fontSize: 12)),
      ],
    );
  }
}

class _SixMonthChart extends StatelessWidget {
  final List<MonthlyTrendPoint> points;
  const _SixMonthChart({required this.points});

  @override
  Widget build(BuildContext context) {
    if (points.isEmpty) return const SizedBox.shrink();
    double maxVal = 1000;
    for (final p in points) {
      if (p.income > maxVal) maxVal = p.income;
      if (p.expense > maxVal) maxVal = p.expense;
    }

    return LineChart(
      LineChartData(
        minY: 0,
        maxY: maxVal * 1.15,
        gridData: const FlGridData(show: false),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (val, meta) {
                final idx = val.toInt();
                if (idx < 0 || idx >= points.length) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(points[idx].label, style: const TextStyle(fontSize: 11)),
                );
              },
            ),
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: List.generate(
              points.length,
              (i) => FlSpot(i.toDouble(), points[i].income),
            ),
            isCurved: true,
            color: AppColors.income,
            barWidth: 3,
            dotData: const FlDotData(show: false),
          ),
          LineChartBarData(
            spots: List.generate(
              points.length,
              (i) => FlSpot(i.toDouble(), points[i].expense),
            ),
            isCurved: true,
            color: AppColors.expense,
            barWidth: 3,
            dotData: const FlDotData(show: false),
          ),
        ],
      ),
    );
  }
}

class _SpendHeatmap extends StatelessWidget {
  final Map<DateTime, double> dailySpend;
  const _SpendHeatmap({required this.dailySpend});

  @override
  Widget build(BuildContext context) {
    final entries = dailySpend.entries.toList();
    double maxDay = 1;
    for (final e in entries) {
      if (e.value > maxDay) maxDay = e.value;
    }

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: entries.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 7,
        mainAxisSpacing: 6,
        crossAxisSpacing: 6,
      ),
      itemBuilder: (context, i) {
        final entry = entries[i];
        final ratio = (entry.value / maxDay).clamp(0.0, 1.0);
        final color = entry.value <= 0
            ? AppColors.primary.withValues(alpha: 0.08)
            : Color.lerp(
                AppColors.primary.withValues(alpha: 0.25),
                AppColors.expense,
                ratio,
              )!;

        return Tooltip(
          message: '${Formatters.shortDate(entry.key)}: ${Formatters.currency(entry.value)}',
          child: Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              '${entry.key.day}',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: ratio > 0.55 ? Colors.white : null,
              ),
            ),
          ),
        );
      },
    );
  }
}
