import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/tour/tour_controller.dart';
import '../../providers/settings_provider.dart';
import '../ai_chat/ai_chat_screen.dart';
import '../budgets/budgets_screen.dart';
import '../dashboard/dashboard_screen.dart';
import '../goals/goals_screen.dart';
import '../transactions/add_transaction_sheet.dart';
import '../transactions/transactions_screen.dart';

class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  int _index = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(tourProvider.notifier).registerTabSwitcher((tab) {
        if (mounted) setState(() => _index = tab.clamp(0, 4));
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(stringsProvider);
    final tourActive = ref.watch(tourProvider.select((t) => t.isActive));

    final pages = [
      DashboardScreen(
        onOpenAiTab: () => setState(() => _index = 3),
        onOpenTransactionsTab: () => setState(() => _index = 1),
      ),
      const TransactionsScreen(),
      const BudgetsScreen(),
      const AiChatScreen(),
      const GoalsScreen(),
    ];

    return Scaffold(
      body: IndexedStack(index: _index, children: pages),
      floatingActionButton: _index == 3
          ? null
          : FloatingActionButton(
              key: TourKeys.addFab,
              onPressed: () => showAddTransactionSheet(
                context,
                source: tourActive ? 'tour' : 'user',
              ),
              tooltip: strings.addTransaction,
              child: const Icon(Icons.add_rounded, size: 28),
            ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.home_outlined),
            selectedIcon: const Icon(Icons.home_rounded),
            label: strings.navHome,
          ),
          NavigationDestination(
            icon: const Icon(Icons.receipt_long_outlined),
            selectedIcon: const Icon(Icons.receipt_long_rounded),
            label: strings.navTransactions,
          ),
          NavigationDestination(
            icon: const Icon(Icons.pie_chart_outline),
            selectedIcon: const Icon(Icons.pie_chart_rounded),
            label: strings.navBudgets,
          ),
          NavigationDestination(
            icon: const Icon(Icons.auto_awesome_outlined),
            selectedIcon: const Icon(Icons.auto_awesome),
            label: strings.navAi,
          ),
          NavigationDestination(
            icon: const Icon(Icons.flag_outlined),
            selectedIcon: const Icon(Icons.flag_rounded),
            label: strings.navGoals,
          ),
        ],
      ),
    );
  }
}
