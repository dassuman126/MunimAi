import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/munim_logo.dart';
import '../../data/services/export_report_service.dart';
import '../../providers/finance_provider.dart';
import '../../providers/settings_provider.dart';

class AnalyticsScreen extends ConsumerWidget {
  const AnalyticsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final finance = ref.watch(financeProvider);
    final strings = ref.watch(stringsProvider);
    final fColors = Theme.of(context).extension<FinanceColors>()!;

    final catMap = finance.categoryMap;
    final catEntries = finance.monthCategorySpend.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final trend = finance.sixMonthTrend;

    final momDiff = finance.monthExpense - finance.prevMonthExpense;
    final momPct = finance.prevMonthExpense > 0
        ? (momDiff / finance.prevMonthExpense * 100)
        : 0.0;

    return Scaffold(
      appBar: AppBar(
        title: MunimBrandTitle(title: strings.analytics),
        actions: [
          IconButton(
            tooltip: 'Export Monthly PDF Report',
            icon: const Icon(Icons.picture_as_pdf_outlined),
            onPressed: () async {
              await ExportReportService.generateAndPreviewMonthlyPdf(
                summary: finance.buildSummary(),
                monthTransactions: finance.monthTransactions,
                categoryMap: catMap,
              );
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          // MoM & Forecast cards
          Row(
            children: [
              Expanded(
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('vs Last Month', style: Theme.of(context).textTheme.bodySmall),
                        const SizedBox(height: 6),
                        Text(
                          '${momDiff >= 0 ? '+' : ''}${momPct.toStringAsFixed(1)}%',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: momDiff > 0 ? fColors.expense : fColors.income,
                          ),
                        ),
                        Text(
                          Formatters.currency(momDiff.abs()),
                          style: TextStyle(fontSize: 12, color: fColors.muted),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Month-End Forecast', style: Theme.of(context).textTheme.bodySmall),
                        const SizedBox(height: 6),
                        Text(
                          Formatters.compactCurrency(finance.projectedMonthEndExpense),
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: AppColors.secondary,
                          ),
                        ),
                        Text(
                          'Run-rate estimate',
                          style: TextStyle(fontSize: 12, color: fColors.muted),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Bar Chart Income vs Expense
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('6-Month Income vs Expense', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 190,
                    child: BarChart(
                      BarChartData(
                        gridData: const FlGridData(show: false),
                        borderData: FlBorderData(show: false),
                        titlesData: FlTitlesData(
                          leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                          bottomTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              getTitlesWidget: (val, _) {
                                final idx = val.toInt();
                                if (idx < 0 || idx >= trend.length) return const SizedBox.shrink();
                                return Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: Text(trend[idx].label, style: const TextStyle(fontSize: 11)),
                                );
                              },
                            ),
                          ),
                        ),
                        barGroups: List.generate(trend.length, (i) {
                          return BarChartGroupData(
                            x: i,
                            barsSpace: 4,
                            barRods: [
                              BarChartRodData(
                                toY: trend[i].income,
                                color: AppColors.income,
                                width: 10,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              BarChartRodData(
                                toY: trend[i].expense,
                                color: AppColors.expense,
                                width: 10,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ],
                          );
                        }),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Category Drill-down
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Category Drill-Down', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 12),
                  if (catEntries.isEmpty)
                    Text('No spending data for this month.', style: TextStyle(color: fColors.muted))
                  else
                    ...catEntries.map((entry) {
                      final cat = catMap[entry.key];
                      final ratio = finance.monthExpense > 0
                          ? (entry.value / finance.monthExpense).clamp(0.0, 1.0)
                          : 0.0;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    Icon(cat?.icon ?? Icons.category,
                                        size: 18, color: cat?.color ?? AppColors.primary),
                                    const SizedBox(width: 8),
                                    Text(cat?.name ?? 'Other',
                                        style: const TextStyle(fontWeight: FontWeight.w600)),
                                  ],
                                ),
                                Text(
                                  '${Formatters.currency(entry.value)} (${(ratio * 100).toStringAsFixed(0)}%)',
                                  style: const TextStyle(fontWeight: FontWeight.w700),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: LinearProgressIndicator(
                                value: ratio,
                                minHeight: 7,
                                color: cat?.color ?? AppColors.primary,
                                backgroundColor:
                                    (cat?.color ?? AppColors.primary).withValues(alpha: 0.12),
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          ElevatedButton.icon(
            onPressed: () async {
              await ExportReportService.generateAndPreviewMonthlyPdf(
                summary: finance.buildSummary(),
                monthTransactions: finance.monthTransactions,
                categoryMap: catMap,
              );
            },
            icon: const Icon(Icons.picture_as_pdf),
            label: const Text('Generate AI Monthly PDF Report'),
          ),
        ],
      ),
    );
  }
}
