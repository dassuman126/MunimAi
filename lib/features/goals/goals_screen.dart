import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../core/theme/app_theme.dart';
import '../../core/tour/tour_controller.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/munim_logo.dart';
import '../../domain/models/finance_models.dart';
import '../../providers/finance_provider.dart';
import '../../providers/settings_provider.dart';

class GoalsScreen extends ConsumerWidget {
  const GoalsScreen({super.key});

  Future<void> _showCreateGoalDialog(BuildContext context, WidgetRef ref) async {
    final titleCtrl = TextEditingController();
    final targetCtrl = TextEditingController();
    final savedCtrl = TextEditingController(text: '0');
    final monthlyCtrl = TextEditingController(text: '5000');

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('New Financial Goal'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                decoration: const InputDecoration(labelText: 'Goal Title', hintText: 'Emergency Fund / Laptop'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: targetCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(prefixText: '₹ ', labelText: 'Target Amount'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: savedCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(prefixText: '₹ ', labelText: 'Already Saved'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: monthlyCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(prefixText: '₹ ', labelText: 'Monthly Contribution'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save Goal')),
        ],
      ),
    );

    final title = titleCtrl.text.trim();
    final target = double.tryParse(targetCtrl.text.trim()) ?? 0;
    final saved = double.tryParse(savedCtrl.text.trim()) ?? 0;
    final monthly = double.tryParse(monthlyCtrl.text.trim()) ?? 5000;
    titleCtrl.dispose();
    targetCtrl.dispose();
    savedCtrl.dispose();
    monthlyCtrl.dispose();

    if (ok == true) {
      if (title.isNotEmpty && target > 0) {
        final monthsNeeded = monthly > 0 ? ((target - saved).clamp(0, target) / monthly).ceil() : 12;
        final goal = GoalItem(
          id: 'goal_${const Uuid().v4()}',
          title: title,
          targetAmount: target,
          savedAmount: saved,
          targetDate: DateTime.now().add(Duration(days: monthsNeeded * 30)),
          monthlyContribution: monthly,
          colorValue: AppColors.primary.toARGB32(),
          iconCodePoint: AppIcons.emergency,
        );
        await ref.read(financeProvider.notifier).saveGoal(goal);
      }
    }
  }

  Future<void> _showContributeDialog(
    BuildContext context,
    WidgetRef ref,
    GoalItem goal,
  ) async {
    final ctrl = TextEditingController(text: goal.monthlyContribution.toStringAsFixed(0));
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Add to ${goal.title}'),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(prefixText: '₹ ', labelText: 'Contribution Amount'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Add')),
        ],
      ),
    );
    final val = double.tryParse(ctrl.text.trim());
    ctrl.dispose();
    if (ok == true) {
      if (val != null && val > 0) {
        await ref.read(financeProvider.notifier).contributeGoal(goal, val);
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final finance = ref.watch(financeProvider);
    final strings = ref.watch(stringsProvider);
    final fColors = Theme.of(context).extension<FinanceColors>()!;

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: MunimBrandTitle(title: strings.financialGoals),
          actions: [
            IconButton(
              key: TourKeys.goalsAddBtn,
              tooltip: 'New Goal',
              icon: const Icon(Icons.add_circle_outline),
              onPressed: () => _showCreateGoalDialog(context, ref),
            ),
          ],
          bottom: TabBar(
            key: TourKeys.goalsTabs,
            tabs: [
              Tab(text: strings.financialGoals),
              Tab(text: strings.recurringBills),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            // Goals Tab
            ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
              children: [
                if (finance.goals.isEmpty)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        children: [
                          const Icon(Icons.flag_outlined, size: 42, color: AppColors.primary),
                          const SizedBox(height: 8),
                          const Text('Plan an emergency fund, trip, or gadget goal.'),
                          const SizedBox(height: 12),
                          ElevatedButton(
                            onPressed: () => _showCreateGoalDialog(context, ref),
                            child: const Text('Create First Goal'),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  ...finance.goals.map((g) {
                    final monthsLeft = g.monthlyContribution > 0
                        ? (g.remaining / g.monthlyContribution).ceil()
                        : 0;
                    final eta = DateTime.now().add(Duration(days: monthsLeft * 30));

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  CircleAvatar(
                                    backgroundColor: g.color.withValues(alpha: 0.14),
                                    child: Icon(g.icon, color: g.color),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          g.title,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 16,
                                          ),
                                        ),
                                        Text(
                                          '${Formatters.currency(g.savedAmount)} of ${Formatters.currency(g.targetAmount)}',
                                          style: Theme.of(context).textTheme.bodySmall,
                                        ),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.delete_outline, size: 20),
                                    onPressed: () =>
                                        ref.read(financeProvider.notifier).deleteGoal(g.id),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: LinearProgressIndicator(
                                  value: g.progress,
                                  minHeight: 10,
                                  color: g.color,
                                  backgroundColor: g.color.withValues(alpha: 0.12),
                                ),
                              ),
                              const SizedBox(height: 10),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      g.remaining <= 0
                                          ? 'Goal Achieved!'
                                          : 'AI Forecast: At ${Formatters.currency(g.monthlyContribution)}/mo → ${Formatters.monthLabel(eta)}',
                                      style: TextStyle(fontSize: 12, color: fColors.muted),
                                    ),
                                  ),
                                  TextButton.icon(
                                    onPressed: () => _showContributeDialog(context, ref, g),
                                    icon: const Icon(Icons.add, size: 16),
                                    label: const Text('Top Up'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }),
              ],
            ),

            // Recurring Bills & SIP Tab
            ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
              children: [
                if (finance.recurringRules.isEmpty)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        'No recurring bills or SIPs yet. Toggle "Repeat" when adding a transaction!',
                        style: TextStyle(color: fColors.muted),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  )
                else
                  ...finance.recurringRules.map((rule) {
                    final cat = finance.categoryMap[rule.categoryId];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Card(
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor:
                                (cat?.color ?? AppColors.secondary).withValues(alpha: 0.14),
                            child: Icon(
                              cat?.icon ?? Icons.repeat,
                              color: cat?.color ?? AppColors.secondary,
                            ),
                          ),
                          title: Text(
                            rule.title,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            '${rule.interval.name.toUpperCase()} • Next: ${Formatters.fullDate(rule.nextDueDate)}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    Formatters.currency(rule.amount),
                                    style: const TextStyle(fontWeight: FontWeight.w700),
                                  ),
                                  InkWell(
                                    onTap: () {
                                      ref.read(financeProvider.notifier).logRecurringNow(rule);
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(content: Text('Logged ${rule.title}')),
                                      );
                                    },
                                    child: const Text(
                                      'Log now',
                                      style: TextStyle(
                                        color: AppColors.primary,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              IconButton(
                                icon: const Icon(Icons.delete_outline, size: 18),
                                onPressed: () => ref
                                    .read(financeProvider.notifier)
                                    .deleteRecurringRule(rule.id),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
