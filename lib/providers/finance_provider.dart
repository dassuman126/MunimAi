import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../core/utils/formatters.dart';
import '../data/db/app_database.dart';
import '../data/services/accountant_engine.dart';
import '../data/services/notification_service.dart';
import '../domain/models/advanced_models.dart';
import '../domain/models/finance_models.dart';
import 'settings_provider.dart';

class MonthlyTrendPoint {
  final String label;
  final double income;
  final double expense;
  const MonthlyTrendPoint({
    required this.label,
    required this.income,
    required this.expense,
  });
}

class FinanceState {
  final bool isLoading;
  final DateTime selectedMonth;
  final String activeScope; // 'all' | 'personal' | 'family' | 'business'
  final List<AccountItem> accounts;
  final List<CategoryItem> categories;
  final List<TransactionItem> transactions;
  final List<BudgetItem> budgets;
  final List<GoalItem> goals;
  final List<RecurringRule> recurringRules;
  final Map<String, String> learnedCategoryRules;
  final List<WealthItem> wealthItems;
  final List<DebtItem> debtItems;
  final List<InvoiceItem> invoices;
  final List<AssetItem> assets;

  const FinanceState({
    this.isLoading = true,
    required this.selectedMonth,
    this.activeScope = 'all',
    this.accounts = const [],
    this.categories = const [],
    this.transactions = const [],
    this.budgets = const [],
    this.goals = const [],
    this.recurringRules = const [],
    this.learnedCategoryRules = const {},
    this.wealthItems = const [],
    this.debtItems = const [],
    this.invoices = const [],
    this.assets = const [],
  });

  FinanceState copyWith({
    bool? isLoading,
    DateTime? selectedMonth,
    String? activeScope,
    List<AccountItem>? accounts,
    List<CategoryItem>? categories,
    List<TransactionItem>? transactions,
    List<BudgetItem>? budgets,
    List<GoalItem>? goals,
    List<RecurringRule>? recurringRules,
    Map<String, String>? learnedCategoryRules,
    List<WealthItem>? wealthItems,
    List<DebtItem>? debtItems,
    List<InvoiceItem>? invoices,
    List<AssetItem>? assets,
  }) =>
      FinanceState(
        isLoading: isLoading ?? this.isLoading,
        selectedMonth: selectedMonth ?? this.selectedMonth,
        activeScope: activeScope ?? this.activeScope,
        accounts: accounts ?? this.accounts,
        categories: categories ?? this.categories,
        transactions: transactions ?? this.transactions,
        budgets: budgets ?? this.budgets,
        goals: goals ?? this.goals,
        recurringRules: recurringRules ?? this.recurringRules,
        learnedCategoryRules: learnedCategoryRules ?? this.learnedCategoryRules,
        wealthItems: wealthItems ?? this.wealthItems,
        debtItems: debtItems ?? this.debtItems,
        invoices: invoices ?? this.invoices,
        assets: assets ?? this.assets,
      );

  bool matchesScope(TransactionItem t) {
    if (activeScope == 'all') return true;
    if (activeScope == 'business') return t.isBusiness || t.ledgerScope == 'business';
    return t.ledgerScope == activeScope;
  }

  List<TransactionItem> get scopedTransactions =>
      transactions.where(matchesScope).toList();

  Map<String, CategoryItem> get categoryMap =>
      {for (final c in categories) c.id: c};

  Map<String, AccountItem> get accountMap =>
      {for (final a in accounts) a.id: a};

  String get currentMonthKey => Formatters.monthKey(selectedMonth);

  List<TransactionItem> get monthTransactions => scopedTransactions
      .where((t) =>
          t.date.year == selectedMonth.year &&
          t.date.month == selectedMonth.month)
      .toList();

  double get monthIncome => monthTransactions
      .where(AccountantEngine.isCountedIncome)
      .fold(0.0, (sum, t) => sum + t.amount);

  double get monthExpense => monthTransactions
      .where(AccountantEngine.isCountedExpense)
      .fold(0.0, (sum, t) => sum + t.amount);

  double get prevMonthExpense {
    final prev = DateTime(selectedMonth.year, selectedMonth.month - 1, 1);
    return scopedTransactions
        .where((t) =>
            AccountantEngine.isCountedExpense(t) &&
            t.date.year == prev.year &&
            t.date.month == prev.month)
        .fold(0.0, (sum, t) => sum + t.amount);
  }

  SafeToSpendResult get safeToSpend => AccountantEngine.calculateSafeToSpend(
        accounts: accounts,
        transactions: transactions,
        rules: recurringRules,
        currentBudgets: currentMonthBudgets,
      );

  CashFlowForecastResult get cashFlowForecast => AccountantEngine.forecastCashFlow(
        accounts: accounts,
        transactions: transactions,
        rules: recurringRules,
      );

  List<BillCalendarItem> get billCalendar => AccountantEngine.buildBillCalendar(
        rules: recurringRules,
        transactions: transactions,
      );

  MonthlyCloseReport get monthlyClose => AccountantEngine.buildMonthlyClose(
        month: selectedMonth,
        transactions: transactions,
        categoryMap: categoryMap,
        budgets: currentMonthBudgets,
        rules: recurringRules,
      );

  List<LeakFinding> get leakFindings => AccountantEngine.findLeaks(
        transactions: transactions,
        rules: recurringRules,
      );

  ReconciliationReport get reconciliationReport =>
      AccountantEngine.analyzeLedger(transactions);

  double accountBalance(AccountItem acc) {
    double bal = acc.initialBalance;
    for (final t in transactions) {
      if (t.accountId == acc.id) {
        bal += t.type == TransactionType.income ? t.amount : -t.amount;
      } else if (t.isTransfer && t.transferAccountId == acc.id) {
        bal += t.amount;
      }
    }
    return bal;
  }

  int get tourPracticeCount =>
      transactions.where((t) => t.source == 'tour').length;

  double get netWorth =>
      accounts.fold(0.0, (sum, acc) => sum + accountBalance(acc));

  Map<String, double> get monthCategorySpend {
    final map = <String, double>{};
    for (final t in monthTransactions) {
      if (AccountantEngine.isCountedExpense(t)) {
        map[t.categoryId] = (map[t.categoryId] ?? 0) + t.amount;
      }
    }
    return map;
  }

  List<BudgetItem> get currentMonthBudgets =>
      budgets.where((b) => b.monthKey == currentMonthKey).toList();

  List<MonthlyTrendPoint> get sixMonthTrend {
    final points = <MonthlyTrendPoint>[];
    for (int i = 5; i >= 0; i--) {
      final m = DateTime(selectedMonth.year, selectedMonth.month - i, 1);
      final mTx = scopedTransactions.where(
        (t) => t.date.year == m.year && t.date.month == m.month,
      );
      final inc = mTx
          .where(AccountantEngine.isCountedIncome)
          .fold(0.0, (s, t) => s + t.amount);
      final exp = mTx
          .where(AccountantEngine.isCountedExpense)
          .fold(0.0, (s, t) => s + t.amount);
      const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
      points.add(MonthlyTrendPoint(
        label: months[m.month - 1],
        income: inc,
        expense: exp,
      ));
    }
    return points;
  }

  /// Daily spending for the last 28 days (for heatmap)
  Map<DateTime, double> get dailySpendHeatmap {
    final now = DateTime.now();
    final map = <DateTime, double>{};
    for (int i = 27; i >= 0; i--) {
      final day = DateTime(now.year, now.month, now.day - i);
      map[day] = 0;
    }
    for (final t in transactions) {
      if (t.type == TransactionType.expense) {
        final key = DateTime(t.date.year, t.date.month, t.date.day);
        if (map.containsKey(key)) {
          map[key] = (map[key] ?? 0) + t.amount;
        }
      }
    }
    return map;
  }

  /// Anomaly / duplicate / subscription leak detection
  List<String> get anomalyAlerts {
    final alerts = <String>[];
    final byMerchantAmount = <String, int>{};
    for (final t in monthTransactions.where((e) => e.type == TransactionType.expense)) {
      final key = '${t.merchant.toLowerCase()}_${t.amount.toStringAsFixed(0)}';
      byMerchantAmount[key] = (byMerchantAmount[key] ?? 0) + 1;
    }
    byMerchantAmount.forEach((k, count) {
      if (count > 1 && k.split('_').first.isNotEmpty) {
        final parts = k.split('_');
        alerts.add('Possible duplicate charge: ${parts.first} (₹${parts.last} × $count)');
      }
    });

    final recurringSum = recurringRules
        .where((r) => r.isActive && r.type == TransactionType.expense)
        .fold(0.0, (s, r) => s + r.amount);
    if (recurringSum > 0 && monthIncome > 0 && recurringSum > monthIncome * 0.45) {
      alerts.add(
        'Fixed commitments (${Formatters.currency(recurringSum)}) exceed 45% of monthly income.',
      );
    }
    return alerts;
  }

  double get projectedMonthEndExpense {
    final now = DateTime.now();
    if (selectedMonth.year != now.year || selectedMonth.month != now.month) {
      return monthExpense;
    }
    final daysInMonth = DateTime(now.year, now.month + 1, 0).day;
    final elapsed = now.day.clamp(1, daysInMonth);
    final avgPerDay = monthExpense / elapsed;
    return avgPerDay * daysInMonth;
  }

  FinancialContextSummary buildSummary() {
    final catMap = categoryMap;
    final namedTotals = <String, double>{};
    monthCategorySpend.forEach((catId, amt) {
      final name = catMap[catId]?.name ?? 'Other';
      namedTotals[name] = (namedTotals[name] ?? 0) + amt;
    });

    final budgetAlerts = <String>[];
    for (final b in currentMonthBudgets) {
      final spent = monthCategorySpend[b.categoryId] ?? 0;
      if (b.limitAmount > 0) {
        final pct = (spent / b.limitAmount * 100).round();
        final name = catMap[b.categoryId]?.name ?? 'Category';
        if (pct >= 100) {
          budgetAlerts.add('$name exceeded ($pct%: ${Formatters.currency(spent)} / ${Formatters.currency(b.limitAmount)})');
        } else if (pct >= 80) {
          budgetAlerts.add('$name nearing limit ($pct% used)');
        }
      }
    }

    final bills = recurringRules
        .where((r) => r.isActive)
        .map((r) => '${r.title}: ${Formatters.currency(r.amount)} (${r.interval.name})')
        .toList();

    final goalList = goals
        .map((g) => '${g.title}: ${Formatters.currency(g.savedAmount)} / ${Formatters.currency(g.targetAmount)}')
        .toList();

    return FinancialContextSummary(
      monthLabel: Formatters.monthLabel(selectedMonth),
      totalIncome: monthIncome,
      totalExpense: monthExpense,
      prevMonthExpense: prevMonthExpense,
      netWorth: netWorth,
      categoryTotals: namedTotals,
      overBudgetAlerts: budgetAlerts,
      upcomingBills: bills,
      goalsSummary: goalList,
      anomalyAlerts: anomalyAlerts,
    );
  }

  String get topAiInsight {
    if (transactions.isEmpty) {
      return 'Welcome to MunimAI! Log your first expense or paste a bank SMS to unlock instant spending insights.';
    }
    final summary = buildSummary();
    if (summary.overBudgetAlerts.isNotEmpty) {
      return 'Alert: ${summary.overBudgetAlerts.first}. Tap to ask MunimAI how to rebalance this month.';
    }
    if (monthIncome > 0) {
      final rate = ((monthIncome - monthExpense) / monthIncome * 100).clamp(-100, 100);
      if (rate >= 25) {
        return 'Great discipline! You are saving ${rate.toStringAsFixed(0)}% of your income this month. Consider topping up a Goal.';
      }
      return 'Projected month-end spend is ${Formatters.currency(projectedMonthEndExpense)}. Tap to chat with MunimAI for a 50/30/20 tune-up.';
    }
    return 'You spent ${Formatters.currency(monthExpense)} in ${Formatters.monthLabel(selectedMonth)}. Tap to inspect your category breakdown with MunimAI.';
  }
}

class FinanceNotifier extends StateNotifier<FinanceState> {
  final Ref _ref;
  final _db = AppDatabase.instance;
  final _uuid = const Uuid();

  FinanceNotifier(this._ref)
      : super(FinanceState(selectedMonth: DateTime(DateTime.now().year, DateTime.now().month, 1))) {
    refresh();
  }

  Future<void> refresh() async {
    final accounts = await _db.getAccounts();
    final categories = await _db.getCategories();
    final transactions = await _db.getTransactions();
    final budgets = await _db.getBudgets();
    final goals = await _db.getGoals();
    final rules = await _db.getRecurringRules();
    final learned = await _db.getLearnedCategoryRules();
    final wealth = await _db.getWealthItems();
    final debts = await _db.getDebtItems();
    final invoices = await _db.getInvoices();
    final assets = await _db.getAssets();

    final scope = _ref.read(settingsProvider).activeLedgerScope;

    state = state.copyWith(
      isLoading: false,
      activeScope: scope,
      accounts: accounts,
      categories: categories,
      transactions: transactions,
      budgets: budgets,
      goals: goals,
      recurringRules: rules,
      learnedCategoryRules: learned,
      wealthItems: wealth,
      debtItems: debts,
      invoices: invoices,
      assets: assets,
    );
  }

  Future<void> setLedgerScope(String scope) async {
    await _ref.read(settingsProvider.notifier).setActiveLedgerScope(scope);
    state = state.copyWith(activeScope: scope);
  }

  void setSelectedMonth(DateTime month) {
    state = state.copyWith(selectedMonth: DateTime(month.year, month.month, 1));
  }

  Future<void> seedDemoData() async {
    await _db.seedSampleData();
    await refresh();
  }

  Future<void> resetAllData() async {
    await _db.clearAllUserTransactionsAndData();
    await refresh();
  }

  Future<void> addOrUpdateTransaction(TransactionItem tx) async {
    final detectedTransfer = tx.isTransfer || AccountantEngine.looksLikeTransfer(tx);
    final toSave = TransactionItem(
      id: tx.id,
      amount: tx.amount,
      type: tx.type,
      categoryId: tx.categoryId,
      accountId: tx.accountId,
      note: tx.note,
      merchant: tx.merchant,
      date: tx.date,
      paymentMode: tx.paymentMode,
      recurringInterval: tx.recurringInterval,
      receiptPath: tx.receiptPath,
      createdAt: tx.createdAt,
      isTransfer: detectedTransfer,
      transferAccountId: tx.transferAccountId,
      isBusiness: tx.isBusiness || tx.ledgerScope == 'business',
      taxTag: tx.taxTag,
      ledgerScope: tx.ledgerScope,
      source: tx.source,
    );
    await _db.upsertTransaction(toSave);
    if (toSave.merchant.trim().length >= 2 && !toSave.isTransfer) {
      await _db.saveLearnedCategoryRule(toSave.merchant, toSave.categoryId);
    }
    if (toSave.isRecurring) {
      final rule = RecurringRule(
        id: 'rec_${toSave.id}',
        title: toSave.merchant.isNotEmpty
            ? toSave.merchant
            : (toSave.note.isNotEmpty ? toSave.note : 'Recurring'),
        amount: toSave.amount,
        type: toSave.type,
        categoryId: toSave.categoryId,
        accountId: toSave.accountId,
        paymentMode: toSave.paymentMode,
        interval: toSave.recurringInterval,
        nextDueDate: _nextDate(toSave.date, toSave.recurringInterval),
      );
      await _db.upsertRecurringRule(rule);
    }
    await refresh();
    await _checkBudgetThresholdAlert(toSave);
  }

  Future<void> markAsTransfer(TransactionItem tx, {bool isTransfer = true}) async {
    await _db.upsertTransaction(
      TransactionItem(
        id: tx.id,
        amount: tx.amount,
        type: tx.type,
        categoryId: tx.categoryId,
        accountId: tx.accountId,
        note: tx.note,
        merchant: tx.merchant,
        date: tx.date,
        paymentMode: tx.paymentMode,
        recurringInterval: tx.recurringInterval,
        receiptPath: tx.receiptPath,
        createdAt: tx.createdAt,
        isTransfer: isTransfer,
        transferAccountId: tx.transferAccountId,
        isBusiness: tx.isBusiness,
        taxTag: tx.taxTag,
        ledgerScope: tx.ledgerScope,
        source: tx.source,
      ),
    );
    await refresh();
  }

  Future<int> deleteTourPracticeEntries() async {
    final removed = await _db.deleteTourPracticeEntries();
    await refresh();
    return removed;
  }

  Future<void> saveWealth(WealthItem item) async {
    await _db.upsertWealthItem(item);
    await refresh();
  }

  Future<void> deleteWealth(String id) async {
    await _db.deleteWealthItem(id);
    await refresh();
  }

  Future<void> saveDebt(DebtItem item) async {
    await _db.upsertDebtItem(item);
    await refresh();
  }

  Future<void> deleteDebt(String id) async {
    await _db.deleteDebtItem(id);
    await refresh();
  }

  Future<void> saveInvoice(InvoiceItem item) async {
    await _db.upsertInvoice(item);
    await refresh();
  }

  Future<void> updateInvoiceStatus(InvoiceItem inv, String newStatus) async {
    await _db.upsertInvoice(
      InvoiceItem(
        id: inv.id,
        invoiceNumber: inv.invoiceNumber,
        clientName: inv.clientName,
        clientPhone: inv.clientPhone,
        subtotal: inv.subtotal,
        gstPercent: inv.gstPercent,
        tdsPercent: inv.tdsPercent,
        status: newStatus,
        dueDate: inv.dueDate,
        createdAt: inv.createdAt,
      ),
    );
    await refresh();
  }

  Future<void> deleteInvoice(String id) async {
    await _db.deleteInvoice(id);
    await refresh();
  }

  Future<void> saveAsset(AssetItem item) async {
    await _db.upsertAsset(item);
    await refresh();
  }

  Future<void> deleteAsset(String id) async {
    await _db.deleteAsset(id);
    await refresh();
  }

  DateTime _nextDate(DateTime from, RecurringInterval interval) {
    switch (interval) {
      case RecurringInterval.daily:
        return from.add(const Duration(days: 1));
      case RecurringInterval.weekly:
        return from.add(const Duration(days: 7));
      case RecurringInterval.monthly:
        return DateTime(from.year, from.month + 1, from.day);
      case RecurringInterval.yearly:
        return DateTime(from.year + 1, from.month, from.day);
      case RecurringInterval.none:
        return from;
    }
  }

  Future<void> _checkBudgetThresholdAlert(TransactionItem tx) async {
    if (tx.type != TransactionType.expense) return;
    final alertsOn = _ref.read(settingsProvider).budgetAlertsEnabled;
    if (!alertsOn) return;

    final mKey = Formatters.monthKey(tx.date);
    final budget = state.budgets
        .where((b) => b.categoryId == tx.categoryId && b.monthKey == mKey)
        .firstOrNull;
    if (budget == null || budget.limitAmount <= 0) return;

    final spent = state.transactions
        .where((t) =>
            t.type == TransactionType.expense &&
            t.categoryId == tx.categoryId &&
            Formatters.monthKey(t.date) == mKey)
        .fold(0.0, (s, t) => s + t.amount);
    final pct = (spent / budget.limitAmount * 100).round();
    if (pct >= 80) {
      final catName = state.categoryMap[tx.categoryId]?.name ?? 'Category';
      await NotificationService.instance.showBudgetAlert(
        categoryName: catName,
        percentUsed: pct,
      );
    }
  }

  Future<void> deleteTransaction(String id) async {
    await _db.deleteTransaction(id);
    await refresh();
  }

  Future<void> saveBudget(String categoryId, double limit) async {
    final existing = state.currentMonthBudgets
        .where((b) => b.categoryId == categoryId)
        .firstOrNull;
    final item = BudgetItem(
      id: existing?.id ?? 'bud_${_uuid.v4()}',
      categoryId: categoryId,
      monthKey: state.currentMonthKey,
      limitAmount: limit,
    );
    await _db.upsertBudget(item);
    await refresh();
  }

  Future<void> deleteBudget(String id) async {
    await _db.deleteBudget(id);
    await refresh();
  }

  Future<void> saveGoal(GoalItem goal) async {
    await _db.upsertGoal(goal);
    await refresh();
  }

  Future<void> contributeGoal(GoalItem goal, double amount) async {
    final updated = GoalItem(
      id: goal.id,
      title: goal.title,
      targetAmount: goal.targetAmount,
      savedAmount: goal.savedAmount + amount,
      targetDate: goal.targetDate,
      monthlyContribution: goal.monthlyContribution,
      colorValue: goal.colorValue,
      iconCodePoint: goal.iconCodePoint,
    );
    await _db.upsertGoal(updated);
    await refresh();
  }

  Future<void> deleteGoal(String id) async {
    await _db.deleteGoal(id);
    await refresh();
  }

  Future<void> saveCategory(CategoryItem cat) async {
    await _db.upsertCategory(cat);
    await refresh();
  }

  Future<void> deleteCategory(String id) async {
    await _db.deleteCategory(id);
    await refresh();
  }

  Future<void> saveAccount(AccountItem acc) async {
    await _db.upsertAccount(acc);
    await refresh();
  }

  Future<void> deleteAccount(String id) async {
    await _db.deleteAccount(id);
    await refresh();
  }

  Future<int> addTransactionsBulk(List<TransactionItem> items) async {
    int added = 0;
    for (final tx in items) {
      await _db.upsertTransaction(tx);
      added++;
    }
    await refresh();
    return added;
  }

  String findAccountIdForMode(PaymentMode mode) {
    final lowerKind = switch (mode) {
      PaymentMode.bank => 'bank',
      PaymentMode.upi || PaymentMode.wallet => 'upi',
      PaymentMode.cash => 'cash',
      PaymentMode.card => 'card',
    };
    final match = state.accounts.where(
      (a) => a.kind.toLowerCase().contains(lowerKind),
    );
    if (match.isNotEmpty) return match.first.id;
    return state.accounts.firstOrNull?.id ?? 'acc_upi';
  }

  Future<void> deleteRecurringRule(String id) async {
    await _db.deleteRecurringRule(id);
    await refresh();
  }

  Future<void> logRecurringNow(RecurringRule rule) async {
    final now = DateTime.now();
    final tx = TransactionItem(
      id: 'tx_${_uuid.v4()}',
      amount: rule.amount,
      type: rule.type,
      categoryId: rule.categoryId,
      accountId: rule.accountId,
      note: '${rule.title} (Recurring)',
      merchant: rule.title,
      date: now,
      paymentMode: rule.paymentMode,
      recurringInterval: rule.interval,
      createdAt: now,
    );
    await _db.upsertTransaction(tx);
    await _db.upsertRecurringRule(RecurringRule(
      id: rule.id,
      title: rule.title,
      amount: rule.amount,
      type: rule.type,
      categoryId: rule.categoryId,
      accountId: rule.accountId,
      paymentMode: rule.paymentMode,
      interval: rule.interval,
      nextDueDate: _nextDate(rule.nextDueDate, rule.interval),
      isActive: rule.isActive,
    ));
    await refresh();
  }
}

final financeProvider = StateNotifierProvider<FinanceNotifier, FinanceState>(
  (ref) => FinanceNotifier(ref),
);
