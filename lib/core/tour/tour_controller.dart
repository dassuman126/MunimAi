import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../providers/settings_provider.dart';

/// Shared GlobalKeys so the live tour can spotlight buttons on every page.
class TourKeys {
  TourKeys._();

  // Dashboard (Tab 0)
  static final spaceSwitcher = GlobalKey(debugLabel: 'tour_spaces');
  static final netWorthCard = GlobalKey(debugLabel: 'tour_net_worth');
  static final safeToSpend = GlobalKey(debugLabel: 'tour_safe_to_spend');
  static final accountsStrip = GlobalKey(debugLabel: 'tour_accounts_strip');
  static final quickTools = GlobalKey(debugLabel: 'tour_quick_tools');
  static final topBarActions = GlobalKey(debugLabel: 'tour_top_actions');
  static final addFab = GlobalKey(debugLabel: 'tour_add_fab');

  // Transactions (Tab 1)
  static final txSearch = GlobalKey(debugLabel: 'tour_tx_search');
  static final txImportActions = GlobalKey(debugLabel: 'tour_tx_imports');

  // Budgets (Tab 2)
  static final budgetSummary = GlobalKey(debugLabel: 'tour_budget_summary');
  static final budgetAddBtn = GlobalKey(debugLabel: 'tour_budget_add');

  // MunimAI Chat (Tab 3)
  static final aiRobotHeader = GlobalKey(debugLabel: 'tour_ai_robot');
  static final aiQuickChips = GlobalKey(debugLabel: 'tour_ai_chips');
  static final aiVoiceSend = GlobalKey(debugLabel: 'tour_ai_voice_send');

  // Goals & Bills (Tab 4)
  static final goalsTabs = GlobalKey(debugLabel: 'tour_goals_tabs');
  static final goalsAddBtn = GlobalKey(debugLabel: 'tour_goals_add');

  // Sub-pages
  static final hubTabs = GlobalKey(debugLabel: 'tour_hub_tabs');
  static final wealthTabs = GlobalKey(debugLabel: 'tour_wealth_tabs');
  static final accountsAddBtn = GlobalKey(debugLabel: 'tour_accounts_add');
  static final bankImportBtn = GlobalKey(debugLabel: 'tour_bank_import_btn');
  static final settingsAiCard = GlobalKey(debugLabel: 'tour_settings_ai');
}

class LiveTourStep {
  final String id;
  final String pageLabel;
  final String title;
  final String description;
  final String route; // '/', '/accountant-hub', '/wealth-tax', '/accounts', '/bank-import', '/settings'
  final int? tabIndex;
  final GlobalKey? targetKey;
  final String actionHint;

  const LiveTourStep({
    required this.id,
    required this.pageLabel,
    required this.title,
    required this.description,
    required this.route,
    this.tabIndex,
    this.targetKey,
    this.actionHint = 'Tap Next or try the highlighted control',
  });
}

final List<LiveTourStep> munimLiveTourSteps = [
  LiveTourStep(
    id: 'home_spaces',
    pageLabel: 'Home · Spaces',
    title: 'Switch Personal, Family & Business',
    description:
        'Keep Personal, Family Ledger, and Business books separate with one tap so expenses never mix.',
    route: '/',
    tabIndex: 0,
    targetKey: TourKeys.spaceSwitcher,
  ),
  LiveTourStep(
    id: 'home_networth',
    pageLabel: 'Home · Clickable Dashboard',
    title: 'Every Number Opens Its Data',
    description:
        'Tap Net Worth, Income, Expense, Savings, or any chart slice to open the instant drill-down sheet.',
    route: '/',
    tabIndex: 0,
    targetKey: TourKeys.netWorthCard,
  ),
  LiveTourStep(
    id: 'home_safe',
    pageLabel: 'Home · Safe-to-Spend',
    title: 'Daily Safe-to-Spend & Forecast',
    description:
        'MunimAI subtracts upcoming bills from your liquid balance and shows how much is safe to spend today.',
    route: '/',
    tabIndex: 0,
    targetKey: TourKeys.safeToSpend,
  ),
  LiveTourStep(
    id: 'home_accounts',
    pageLabel: 'Home · Accounts Strip',
    title: 'Bank, UPI, Cash & Credit Cards',
    description:
        'Tap any account card to inspect its transactions, or tap Add Account to add banks, UPI IDs, or cards.',
    route: '/',
    tabIndex: 0,
    targetKey: TourKeys.accountsStrip,
  ),
  LiveTourStep(
    id: 'home_tools',
    pageLabel: 'Home · Smart Tools',
    title: 'One-Tap Accountant & Import Tools',
    description:
        'Jump straight into Accountant Hub, Wealth & Tax, Voice AI, Bank Excel/PDF Import, SMS Paste, or Bill OCR.',
    route: '/',
    tabIndex: 0,
    targetKey: TourKeys.quickTools,
  ),
  LiveTourStep(
    id: 'home_topbar',
    pageLabel: 'Home · Top Bar',
    title: 'Notifications, Analytics & Settings',
    description:
        'Check alerts and announcements, open 6-month Analytics, or customize AI & encrypted backups in Settings.',
    route: '/',
    tabIndex: 0,
    targetKey: TourKeys.topBarActions,
  ),
  LiveTourStep(
    id: 'home_add_fab',
    pageLabel: 'Home · Quick Entry',
    title: 'Add Expense, Income or Transfer',
    description:
        'Tap the + button anytime to open the redesigned 1-screen transaction form with smart merchant matching.',
    route: '/',
    tabIndex: 0,
    targetKey: TourKeys.addFab,
    actionHint: 'Tap + to try adding a practice entry, or tap Next',
  ),
  LiveTourStep(
    id: 'tx_filters',
    pageLabel: 'Transactions · Search & Filter',
    title: 'Search & Filter Your Ledger',
    description:
        'Search merchants or notes, filter by Expense/Income/Category, and swipe left on any row to delete.',
    route: '/',
    tabIndex: 1,
    targetKey: TourKeys.txSearch,
  ),
  LiveTourStep(
    id: 'tx_imports',
    pageLabel: 'Transactions · Bulk Import',
    title: 'Bank Statements & Batch SMS Paste',
    description:
        'Use the top buttons to import Excel/CSV/PDF statements or paste bank/UPI SMS alerts without READ_SMS.',
    route: '/',
    tabIndex: 1,
    targetKey: TourKeys.txImportActions,
  ),
  LiveTourStep(
    id: 'budgets_overview',
    pageLabel: 'Budgets · Monthly Limits',
    title: 'Track Monthly Spend Pace',
    description:
        'Watch overall and per-category progress bars with automatic alerts at 80% and 100% usage.',
    route: '/',
    tabIndex: 2,
    targetKey: TourKeys.budgetSummary,
  ),
  LiveTourStep(
    id: 'budgets_add',
    pageLabel: 'Budgets · Set Budget',
    title: 'Create or Edit a Category Budget',
    description:
        'Tap + here to set a monthly spending cap for Food, Groceries, Shopping, or any custom category.',
    route: '/',
    tabIndex: 2,
    targetKey: TourKeys.budgetAddBtn,
  ),
  LiveTourStep(
    id: 'ai_robot',
    pageLabel: 'MunimAI · Assistant Robot',
    title: 'Meet Your Animated Accountant',
    description:
        'Tap the robot to make it wave! It reacts as it thinks, speaks, and celebrates saved entries.',
    route: '/',
    tabIndex: 3,
    targetKey: TourKeys.aiRobotHeader,
  ),
  LiveTourStep(
    id: 'ai_chips',
    pageLabel: 'MunimAI · Quick Prompts',
    title: 'One-Tap Financial Questions',
    description:
        'Ask "Safe to spend today?", "Monthly close", "Find leaks", or tap an example command to log instantly.',
    route: '/',
    tabIndex: 3,
    targetKey: TourKeys.aiQuickChips,
  ),
  LiveTourStep(
    id: 'ai_voice',
    pageLabel: 'MunimAI · Voice & Chat',
    title: 'Speak in English, हिन्दी, or বাংলা',
    description:
        'Tap the mic button to speak an expense/income/subscription, or type naturally and press Send.',
    route: '/',
    tabIndex: 3,
    targetKey: TourKeys.aiVoiceSend,
  ),
  LiveTourStep(
    id: 'goals_tabs',
    pageLabel: 'Goals & Bills · Planner',
    title: 'Financial Goals & Recurring Bills',
    description:
        'Switch between Savings Goals (with AI target ETA) and Recurring Bills / SIPs you can log in one tap.',
    route: '/',
    tabIndex: 4,
    targetKey: TourKeys.goalsTabs,
  ),
  LiveTourStep(
    id: 'goals_add',
    pageLabel: 'Goals & Bills · New Goal',
    title: 'Add a Goal Anytime',
    description:
        'Tap + to plan an Emergency Fund, Trip, or Purchase with monthly savings forecasts.',
    route: '/',
    tabIndex: 4,
    targetKey: TourKeys.goalsAddBtn,
  ),
  LiveTourStep(
    id: 'sub_hub',
    pageLabel: 'Accountant Hub',
    title: 'Forecast, Monthly Close & Reconcile',
    description:
        'Review 30-day cash-flow shortfalls, Monthly Close top movers, Leak Finder, and duplicate/transfer checks.',
    route: '/accountant-hub',
    targetKey: TourKeys.hubTabs,
  ),
  LiveTourStep(
    id: 'sub_wealth',
    pageLabel: 'Wealth, Debt & Tax',
    title: 'XIRR, Debt Payoff & ITR Prep',
    description:
        'Compare Avalanche vs Snowball debt payoff, track FD/PPF/MF XIRR, and compare Old vs New ITR regimes.',
    route: '/wealth-tax',
    targetKey: TourKeys.wealthTabs,
  ),
  LiveTourStep(
    id: 'sub_accounts',
    pageLabel: 'Accounts Page',
    title: 'Manage Every Wallet & Credit Limit',
    description:
        'Add Bank, UPI, Cash, or Credit Card accounts with utilization bars and opening balances.',
    route: '/accounts',
    targetKey: TourKeys.accountsAddBtn,
  ),
  LiveTourStep(
    id: 'sub_bank_import',
    pageLabel: 'Bank Import Page',
    title: '12 PSU & Private Bank Statements',
    description:
        'Pick an Excel (.xlsx), CSV, or Pro PDF statement and auto-categorize rows locally on your phone.',
    route: '/bank-import',
    targetKey: TourKeys.bankImportBtn,
  ),
  LiveTourStep(
    id: 'sub_settings',
    pageLabel: 'Settings Page',
    title: 'MunimAI Engine, Pro & Encrypted Vault',
    description:
        'Choose Free On-Device, Pro Hosted, or your own API key, enable PIN/Biometric Lock, and back up safely.',
    route: '/settings',
    targetKey: TourKeys.settingsAiCard,
    actionHint: 'Tap Finish to complete the tour!',
  ),
];

class TourState {
  final bool isActive;
  final int stepIndex;
  final int revision;

  const TourState({
    this.isActive = false,
    this.stepIndex = 0,
    this.revision = 0,
  });

  LiveTourStep get currentStep =>
      munimLiveTourSteps[stepIndex.clamp(0, munimLiveTourSteps.length - 1)];

  TourState copyWith({bool? isActive, int? stepIndex, int? revision}) =>
      TourState(
        isActive: isActive ?? this.isActive,
        stepIndex: stepIndex ?? this.stepIndex,
        revision: revision ?? this.revision,
      );
}

class TourController extends StateNotifier<TourState> {
  TourController(this._ref) : super(const TourState());

  final Ref _ref;
  GoRouter? _router;
  void Function(int tabIndex)? _onSwitchTab;

  void attachNavigation({
    required GoRouter router,
    required void Function(int tabIndex) onSwitchTab,
  }) {
    _router = router;
    _onSwitchTab = onSwitchTab;
  }

  void registerTabSwitcher(void Function(int tabIndex) onSwitchTab) {
    _onSwitchTab = onSwitchTab;
  }

  Future<void> start({int fromStep = 0}) async {
    final idx = fromStep.clamp(0, munimLiveTourSteps.length - 1);
    state = TourState(
      isActive: true,
      stepIndex: idx,
      revision: state.revision + 1,
    );
    await _ref.read(settingsProvider.notifier).setTourProgress(stepIndex: idx);
    await _navigateForStep(munimLiveTourSteps[idx]);
  }

  Future<void> goToStep(int index) async {
    if (index < 0) return;
    if (index >= munimLiveTourSteps.length) {
      await finish(completed: true);
      return;
    }
    state = state.copyWith(
      isActive: true,
      stepIndex: index,
      revision: state.revision + 1,
    );
    await _ref.read(settingsProvider.notifier).setTourProgress(stepIndex: index);
    await _navigateForStep(munimLiveTourSteps[index]);
  }

  Future<void> next() => goToStep(state.stepIndex + 1);
  Future<void> back() => goToStep(state.stepIndex - 1);

  Future<void> finish({bool completed = true}) async {
    state = state.copyWith(isActive: false, revision: state.revision + 1);
    await _ref.read(settingsProvider.notifier).setTourProgress(
          stepIndex: completed ? 0 : state.stepIndex,
          completed: completed ? true : null,
        );
    // Return smoothly to home dashboard
    if (_router != null) {
      _router!.go('/');
      _onSwitchTab?.call(0);
    }
  }

  Future<void> _navigateForStep(LiveTourStep step) async {
    final router = _router;
    if (router != null) {
      final currentLoc = router.routerDelegate.currentConfiguration.uri.path;
      if (step.route == '/') {
        if (currentLoc != '/') {
          router.go('/');
        }
        if (step.tabIndex != null) {
          _onSwitchTab?.call(step.tabIndex!);
        }
      } else if (currentLoc != step.route) {
        router.go('/');
        // Push sub-route cleanly so back button returns to home
        await Future<void>.delayed(const Duration(milliseconds: 40));
        router.push(step.route);
      }
    }
  }
}

final tourProvider = StateNotifierProvider<TourController, TourState>(
  (ref) => TourController(ref),
);
