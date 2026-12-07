import 'dart:convert';
import 'dart:io';
import 'dart:math';
import '../../core/utils/formatters.dart';
import '../../domain/models/advanced_models.dart';
import '../../domain/models/finance_models.dart';

class SafeToSpendResult {
  final double liquidBalance;
  final double upcomingBillsTotal;
  final double remainingBudgetReserve;
  final double safeTotal;
  final double safePerDay;
  final int daysRemaining;

  const SafeToSpendResult({
    required this.liquidBalance,
    required this.upcomingBillsTotal,
    required this.remainingBudgetReserve,
    required this.safeTotal,
    required this.safePerDay,
    required this.daysRemaining,
  });
}

class ForecastDay {
  final DateTime date;
  final double projectedBalance;
  final List<String> events;
  const ForecastDay({
    required this.date,
    required this.projectedBalance,
    required this.events,
  });
}

class CashFlowForecastResult {
  final List<ForecastDay> days;
  final double minProjectedBalance;
  final DateTime? shortfallDate;
  final List<String> warnings;

  const CashFlowForecastResult({
    required this.days,
    required this.minProjectedBalance,
    this.shortfallDate,
    required this.warnings,
  });
}

class BillCalendarItem {
  final RecurringRule rule;
  final int daysUntil;
  final bool isPaidThisMonth;
  const BillCalendarItem({
    required this.rule,
    required this.daysUntil,
    required this.isPaidThisMonth,
  });
}

class MonthlyCloseReport {
  final String monthLabel;
  final double income;
  final double expense;
  final double prevExpense;
  final double expenseDelta;
  final double savingsRate;
  final List<String> topMovers;
  final List<String> threeActions;

  const MonthlyCloseReport({
    required this.monthLabel,
    required this.income,
    required this.expense,
    required this.prevExpense,
    required this.expenseDelta,
    required this.savingsRate,
    required this.topMovers,
    required this.threeActions,
  });
}

class LeakFinding {
  final String title;
  final String detail;
  final double annualImpact;
  final String kind; // 'fee' | 'price_rise' | 'subscription'
  const LeakFinding({
    required this.title,
    required this.detail,
    required this.annualImpact,
    required this.kind,
  });
}

class ReconciliationReport {
  final List<TransactionItem> duplicateCandidates;
  final List<TransactionItem> possibleTransfers;
  final int transferCount;
  const ReconciliationReport({
    required this.duplicateCandidates,
    required this.possibleTransfers,
    required this.transferCount,
  });
}

class DebtPayoffPlan {
  final String strategy; // 'Avalanche' | 'Snowball'
  final int monthsToFree;
  final double totalInterestPaid;
  final List<String> payoffOrder;
  const DebtPayoffPlan({
    required this.strategy,
    required this.monthsToFree,
    required this.totalInterestPaid,
    required this.payoffOrder,
  });
}

class TaxComparisonResult {
  final int assessmentStartYear; // e.g. 2026 for FY 2026-27
  final String section80cLabel; // 'Section 123 (ex-80C)' from Apr 2026, else '80C'
  final double grossIncome;
  final double oldTaxableIncome;
  final double newTaxableIncome;
  final double oldRegimeTax;
  final double newRegimeTax;
  final String recommendedRegime;
  final double savings;
  final String suggestedItrForm;
  final List<String> mismatchFlags;

  const TaxComparisonResult({
    required this.assessmentStartYear,
    required this.section80cLabel,
    required this.grossIncome,
    required this.oldTaxableIncome,
    required this.newTaxableIncome,
    required this.oldRegimeTax,
    required this.newRegimeTax,
    required this.recommendedRegime,
    required this.savings,
    required this.suggestedItrForm,
    required this.mismatchFlags,
  });
}

class AdvanceTaxInstallment {
  final String label;
  final DateTime dueDate;
  final int cumulativePercent;
  final double cumulativeDue;
  final double installmentDue;
  final bool isPast;

  const AdvanceTaxInstallment({
    required this.label,
    required this.dueDate,
    required this.cumulativePercent,
    required this.cumulativeDue,
    required this.installmentDue,
    required this.isPast,
  });
}

class AdvanceTaxPlan {
  final double estimatedAnnualTax;
  final double tdsAlreadyDeducted;
  final double netTaxPayable;
  final bool advanceTaxApplicable;
  final List<AdvanceTaxInstallment> installments;
  final String nextDueReminder;

  const AdvanceTaxPlan({
    required this.estimatedAnnualTax,
    required this.tdsAlreadyDeducted,
    required this.netTaxPayable,
    required this.advanceTaxApplicable,
    required this.installments,
    required this.nextDueReminder,
  });
}

class BusinessBooksSummary {
  final double businessIncome;
  final double businessExpense;
  final double claimableExpenseTotal;
  final List<TransactionItem> missingReceiptExpenses;
  final double annualDepreciation;
  final double totalAssetCost;
  final double totalAssetWdv;
  final double actualNetProfit;
  final double presumptive44AdaProfit;
  final double presumptive44Ad6PctProfit;
  final double presumptive44Ad8PctProfit;
  final String bestBookHint;
  final double gstOutputCollected;
  final double gstInputCredit;
  final double gstNetPayable;
  final double annualizedTurnover;
  final double gstLimitThreshold;
  final String? gstLimitAlert;
  final double tdsFromInvoices;
  final double tdsFromLedger;
  final double totalBookTds;
  final double form26asTds;
  final double tdsVariance;
  final bool tdsMatched;
  final double unpaidReceivables30d;
  final double businessForecast30dNet;
  final String businessCashflowNote;

  const BusinessBooksSummary({
    required this.businessIncome,
    required this.businessExpense,
    required this.claimableExpenseTotal,
    required this.missingReceiptExpenses,
    required this.annualDepreciation,
    required this.totalAssetCost,
    required this.totalAssetWdv,
    required this.actualNetProfit,
    required this.presumptive44AdaProfit,
    required this.presumptive44Ad6PctProfit,
    required this.presumptive44Ad8PctProfit,
    required this.bestBookHint,
    required this.gstOutputCollected,
    required this.gstInputCredit,
    required this.gstNetPayable,
    required this.annualizedTurnover,
    required this.gstLimitThreshold,
    this.gstLimitAlert,
    required this.tdsFromInvoices,
    required this.tdsFromLedger,
    required this.totalBookTds,
    required this.form26asTds,
    required this.tdsVariance,
    required this.tdsMatched,
    required this.unpaidReceivables30d,
    required this.businessForecast30dNet,
    required this.businessCashflowNote,
  });
}

class ImportedTaxDocData {
  final String sourceType; // 'AIS' | 'Form 26AS' | 'Form 16'
  final double? salaryIncome;
  final double? otherIncome;
  final double? tdsDeducted;
  final double? sec123Or80c;
  final double? sec80d;
  final double? aisReportedIncome;
  final double? form26asTds;
  final String note;

  const ImportedTaxDocData({
    required this.sourceType,
    this.salaryIncome,
    this.otherIncome,
    this.tdsDeducted,
    this.sec123Or80c,
    this.sec80d,
    this.aisReportedIncome,
    this.form26asTds,
    required this.note,
  });
}

/// Deterministic personal-accountant math engine.
/// Calculations always run in verified Dart code; AI only explains results.
class AccountantEngine {
  /// Excludes self-transfers from expense/income totals
  static bool isCountedExpense(TransactionItem t) =>
      t.type == TransactionType.expense && !t.isTransfer;

  static bool isCountedIncome(TransactionItem t) =>
      t.type == TransactionType.income && !t.isTransfer;

  static bool looksLikeTransfer(TransactionItem t) {
    if (t.isTransfer) return true;
    final text = '${t.merchant} ${t.note}'.toLowerCase();
    return text.contains('self transfer') ||
        text.contains('own account') ||
        text.contains('credit card bill') ||
        text.contains('card payment') ||
        text.contains('cc payment') ||
        text.contains('wallet load') ||
        text.contains('transfer to ');
  }

  static ReconciliationReport analyzeLedger(List<TransactionItem> transactions) {
    final active = transactions.where((t) => !t.isTransfer).toList();
    final duplicates = <TransactionItem>[];
    final transfers = <TransactionItem>[];

    // 1. Detect duplicate entries (same amount, within 24h, same type)
    for (int i = 0; i < active.length; i++) {
      final a = active[i];
      if (looksLikeTransfer(a)) {
        transfers.add(a);
      }
      for (int j = i + 1; j < active.length; j++) {
        final b = active[j];
        final sameAmt = (a.amount - b.amount).abs() < 0.01;
        final hoursDiff = a.date.difference(b.date).abs().inHours;
        final sameAccount = a.accountId == b.accountId;
        final sameType = a.type == b.type;
        if (sameAmt && hoursDiff <= 24 && sameAccount && sameType) {
          if (!duplicates.any((d) => d.id == b.id)) {
            duplicates.add(b);
          }
        }
        // Opposite legs across two different accounts -> likely self-transfer / CC bill payment
        if (sameAmt &&
            hoursDiff <= 48 &&
            a.accountId != b.accountId &&
            a.type != b.type) {
          if (!transfers.any((t) => t.id == a.id)) transfers.add(a);
          if (!transfers.any((t) => t.id == b.id)) transfers.add(b);
        }
      }
    }

    return ReconciliationReport(
      duplicateCandidates: duplicates,
      possibleTransfers: transfers,
      transferCount: transactions.where((t) => t.isTransfer).length,
    );
  }

  static SafeToSpendResult calculateSafeToSpend({
    required List<AccountItem> accounts,
    required List<TransactionItem> transactions,
    required List<RecurringRule> rules,
    required List<BudgetItem> currentBudgets,
    DateTime? nowOverride,
  }) {
    final now = nowOverride ?? DateTime.now();
    final monthEnd = DateTime(now.year, now.month + 1, 0);
    final daysRemaining = (monthEnd.day - now.day + 1).clamp(1, 31);

    double liquid = 0;
    for (final acc in accounts) {
      if (acc.isCreditCard) continue;
      double bal = acc.initialBalance;
      for (final t in transactions) {
        if (t.accountId == acc.id) {
          bal += t.type == TransactionType.income ? t.amount : -t.amount;
        }
      }
      liquid += bal;
    }

    double upcomingBills = 0;
    for (final r in rules.where((r) => r.isActive && r.type == TransactionType.expense)) {
      if (!r.nextDueDate.isBefore(DateTime(now.year, now.month, now.day)) &&
          !r.nextDueDate.isAfter(monthEnd)) {
        upcomingBills += r.amount;
      }
    }

    final monthSpendByCat = <String, double>{};
    for (final t in transactions) {
      if (isCountedExpense(t) &&
          t.date.year == now.year &&
          t.date.month == now.month) {
        monthSpendByCat[t.categoryId] =
            (monthSpendByCat[t.categoryId] ?? 0) + t.amount;
      }
    }

    double budgetReserve = 0;
    for (final b in currentBudgets) {
      final spent = monthSpendByCat[b.categoryId] ?? 0;
      if (b.limitAmount > spent) {
        budgetReserve += (b.limitAmount - spent) * 0.5; // keep 50% buffer
      }
    }

    final safeTotal = (liquid - upcomingBills).clamp(0.0, double.infinity);
    final safePerDay = safeTotal / daysRemaining;

    return SafeToSpendResult(
      liquidBalance: liquid,
      upcomingBillsTotal: upcomingBills,
      remainingBudgetReserve: budgetReserve,
      safeTotal: safeTotal,
      safePerDay: safePerDay,
      daysRemaining: daysRemaining,
    );
  }

  static CashFlowForecastResult forecastCashFlow({
    required List<AccountItem> accounts,
    required List<TransactionItem> transactions,
    required List<RecurringRule> rules,
    DateTime? nowOverride,
    int horizonDays = 30,
  }) {
    final now = nowOverride ?? DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    double balance = 0;
    for (final acc in accounts) {
      if (acc.isCreditCard) continue;
      double b = acc.initialBalance;
      for (final t in transactions) {
        if (t.accountId == acc.id) {
          b += t.type == TransactionType.income ? t.amount : -t.amount;
        }
      }
      balance += b;
    }

    // Trailing 30-day average daily discretionary spend (excluding recurring)
    final cutoff = today.subtract(const Duration(days: 30));
    final recentVarSpend = transactions
        .where((t) =>
            isCountedExpense(t) &&
            !t.isRecurring &&
            t.date.isAfter(cutoff))
        .fold<double>(0, (s, t) => s + t.amount);
    final avgDailyBurn = recentVarSpend / 30.0;

    final days = <ForecastDay>[];
    final warnings = <String>[];
    double minBal = balance;
    DateTime? shortfallDate;

    for (int d = 0; d < horizonDays; d++) {
      final day = today.add(Duration(days: d));
      final events = <String>[];
      if (d > 0) {
        balance -= avgDailyBurn;
      }

      for (final r in rules.where((r) => r.isActive)) {
        final due = DateTime(r.nextDueDate.year, r.nextDueDate.month, r.nextDueDate.day);
        if (due == day) {
          if (r.type == TransactionType.income) {
            balance += r.amount;
            events.add('+${Formatters.currency(r.amount)} ${r.title}');
          } else {
            balance -= r.amount;
            events.add('-${Formatters.currency(r.amount)} ${r.title}');
          }
        }
      }

      if (balance < minBal) minBal = balance;
      if (balance < 0 && shortfallDate == null) {
        shortfallDate = day;
        warnings.add(
          'Projected shortfall of ${Formatters.currency(balance.abs())} on ${Formatters.shortDate(day)}.',
        );
      }

      days.add(ForecastDay(date: day, projectedBalance: balance, events: events));
    }

    if (shortfallDate == null && minBal < 5000) {
      warnings.add(
        'Liquid cushion dips to ${Formatters.currency(minBal)} within 30 days.',
      );
    }

    return CashFlowForecastResult(
      days: days,
      minProjectedBalance: minBal,
      shortfallDate: shortfallDate,
      warnings: warnings,
    );
  }

  static List<BillCalendarItem> buildBillCalendar({
    required List<RecurringRule> rules,
    required List<TransactionItem> transactions,
    DateTime? nowOverride,
  }) {
    final now = nowOverride ?? DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final items = <BillCalendarItem>[];

    for (final r in rules.where((r) => r.isActive)) {
      final due = DateTime(r.nextDueDate.year, r.nextDueDate.month, r.nextDueDate.day);
      final diff = due.difference(today).inDays;
      final paid = transactions.any((t) =>
          t.date.year == now.year &&
          t.date.month == now.month &&
          (t.amount - r.amount).abs() < 1 &&
          (t.merchant.toLowerCase().contains(r.title.toLowerCase()) ||
              t.note.toLowerCase().contains(r.title.toLowerCase())));
      items.add(BillCalendarItem(rule: r, daysUntil: diff, isPaidThisMonth: paid));
    }
    items.sort((a, b) => a.daysUntil.compareTo(b.daysUntil));
    return items;
  }

  static MonthlyCloseReport buildMonthlyClose({
    required DateTime month,
    required List<TransactionItem> transactions,
    required Map<String, CategoryItem> categoryMap,
    required List<BudgetItem> budgets,
    required List<RecurringRule> rules,
  }) {
    final prev = DateTime(month.year, month.month - 1, 1);
    final mTx = transactions.where((t) => t.date.year == month.year && t.date.month == month.month);
    final pTx = transactions.where((t) => t.date.year == prev.year && t.date.month == prev.month);

    final inc = mTx.where(isCountedIncome).fold(0.0, (s, t) => s + t.amount);
    final exp = mTx.where(isCountedExpense).fold(0.0, (s, t) => s + t.amount);
    final prevExp = pTx.where(isCountedExpense).fold(0.0, (s, t) => s + t.amount);

    final mCats = <String, double>{};
    final pCats = <String, double>{};
    for (final t in mTx.where(isCountedExpense)) {
      mCats[t.categoryId] = (mCats[t.categoryId] ?? 0) + t.amount;
    }
    for (final t in pTx.where(isCountedExpense)) {
      pCats[t.categoryId] = (pCats[t.categoryId] ?? 0) + t.amount;
    }

    final movers = <MapEntry<String, double>>[];
    for (final e in mCats.entries) {
      movers.add(MapEntry(e.key, e.value - (pCats[e.key] ?? 0)));
    }
    movers.sort((a, b) => b.value.abs().compareTo(a.value.abs()));

    final topMovers = movers.take(3).map((e) {
      final name = categoryMap[e.key]?.name ?? 'Other';
      final sign = e.value >= 0 ? '+' : '-';
      return '$name: $sign${Formatters.currency(e.value.abs())} vs last month';
    }).toList();

    final actions = <String>[];
    if (movers.isNotEmpty && movers.first.value > 0) {
      final topName = categoryMap[movers.first.key]?.name ?? 'top category';
      actions.add(
        'Cap $topName by 15% next month to save ~${Formatters.currency((mCats[movers.first.key] ?? 0) * 0.15)}.',
      );
    } else {
      actions.add('Maintain your current discretionary spend pace.');
    }

    final overBudget = budgets.where((b) => (mCats[b.categoryId] ?? 0) > b.limitAmount).toList();
    if (overBudget.isNotEmpty) {
      final bName = categoryMap[overBudget.first.categoryId]?.name ?? 'category';
      actions.add('Rebalance $bName budget limit or move ₹1,000 from Wants.');
    } else {
      actions.add('All category budgets stayed on track — keep auto-alerts active.');
    }

    final surplus = inc - exp;
    if (surplus > 0) {
      actions.add('Sweep ${Formatters.currency(surplus * 0.30)} from monthly surplus into your top Goal or Emergency Fund.');
    } else {
      actions.add('Pause non-essential subscriptions (${rules.where((r) => r.isActive).length} active) until cash flow turns positive.');
    }

    final rate = inc > 0 ? ((inc - exp) / inc * 100) : 0.0;
    return MonthlyCloseReport(
      monthLabel: Formatters.monthLabel(month),
      income: inc,
      expense: exp,
      prevExpense: prevExp,
      expenseDelta: exp - prevExp,
      savingsRate: rate,
      topMovers: topMovers,
      threeActions: actions,
    );
  }

  static List<LeakFinding> findLeaks({
    required List<TransactionItem> transactions,
    required List<RecurringRule> rules,
  }) {
    final findings = <LeakFinding>[];

    // 1. Bank charges, late fees, penalties
    for (final t in transactions.where(isCountedExpense)) {
      final text = '${t.merchant} ${t.note}'.toLowerCase();
      if (text.contains('late fee') ||
          text.contains('penalty') ||
          text.contains('surcharge') ||
          text.contains('bounce') ||
          text.contains('overlimit') ||
          text.contains('minimum balance')) {
        findings.add(
          LeakFinding(
            title: 'Avoidable Fee: ${t.merchant.isNotEmpty ? t.merchant : 'Bank Charge'}',
            detail: '${Formatters.currency(t.amount)} on ${Formatters.shortDate(t.date)} (${t.note})',
            annualImpact: t.amount * 4,
            kind: 'fee',
          ),
        );
      }
    }

    // 2. Price rises by merchant across months
    final byMerchant = <String, List<TransactionItem>>{};
    for (final t in transactions.where(isCountedExpense)) {
      final key = t.merchant.trim().toLowerCase();
      if (key.isEmpty) continue;
      byMerchant.putIfAbsent(key, () => []).add(t);
    }
    byMerchant.forEach((m, list) {
      if (list.length >= 2) {
        list.sort((a, b) => a.date.compareTo(b.date));
        final first = list.first.amount;
        final latest = list.last.amount;
        if (first > 0 && latest > first * 1.08 && (latest - first) >= 30 && list.last.isRecurring) {
          findings.add(
            LeakFinding(
              title: 'Price Rise: ${list.last.merchant}',
              detail: 'Jumped from ${Formatters.currency(first)} to ${Formatters.currency(latest)}',
              annualImpact: (latest - first) * 12,
              kind: 'price_rise',
            ),
          );
        }
      }
    });

    // 3. Subscriptions total audit
    final activeSubs = rules.where((r) => r.isActive && r.type == TransactionType.expense).toList();
    if (activeSubs.length >= 3) {
      final yearly = activeSubs.fold<double>(0, (s, r) {
        final mult = switch (r.interval) {
          RecurringInterval.daily => 365,
          RecurringInterval.weekly => 52,
          RecurringInterval.monthly => 12,
          RecurringInterval.yearly => 1,
          RecurringInterval.none => 0,
        };
        return s + r.amount * mult;
      });
      findings.add(
        LeakFinding(
          title: '${activeSubs.length} Active Recurring Commitments',
          detail: 'Review unused OTT, SaaS, or gym renewals',
          annualImpact: yearly,
          kind: 'subscription',
        ),
      );
    }

    return findings;
  }

  /// Deterministic "Ask Your Money" calculation engine before AI narrative
  static String? computeExactLedgerAnswer({
    required String question,
    required List<AccountItem> accounts,
    required List<TransactionItem> transactions,
    required Map<String, CategoryItem> categoryMap,
    required List<BudgetItem> budgets,
    required List<RecurringRule> rules,
    required DateTime selectedMonth,
  }) {
    final q = question.toLowerCase();
    final safe = calculateSafeToSpend(
      accounts: accounts,
      transactions: transactions,
      rules: rules,
      currentBudgets: budgets,
    );

    if (q.contains('safe to spend') || q.contains('spend today')) {
      return 'Verified Ledger Calculation:\n'
          '• Liquid Balance (Bank+UPI+Cash): ${Formatters.currency(safe.liquidBalance)}\n'
          '• Bills due before month-end: ${Formatters.currency(safe.upcomingBillsTotal)}\n'
          '• Safe to spend total (${safe.daysRemaining} days left): ${Formatters.currency(safe.safeTotal)}\n'
          '• **Safe to spend today:** **${Formatters.currency(safe.safePerDay)}/day**';
    }

    if (q.contains('monthly close') || q.contains('what changed')) {
      final close = buildMonthlyClose(
        month: selectedMonth,
        transactions: transactions,
        categoryMap: categoryMap,
        budgets: budgets,
        rules: rules,
      );
      return '**Monthly Close (${close.monthLabel})**:\n'
          '• Income: ${Formatters.currency(close.income)} | Expense: ${Formatters.currency(close.expense)}\n'
          '• Savings Rate: ${close.savingsRate.toStringAsFixed(1)}%\n'
          '• Top Movers:\n${close.topMovers.map((m) => '  - $m').join('\n')}\n'
          '• **3 Next Actions:**\n${close.threeActions.asMap().entries.map((e) => '  ${e.key + 1}. ${e.value}').join('\n')}';
    }

    if (q.contains('leak') || q.contains('fee') || q.contains('price rise')) {
      final leaks = findLeaks(transactions: transactions, rules: rules);
      if (leaks.isEmpty) {
        return 'Verified Ledger Scan: No hidden bank fees, late penalties, or subscription price jumps detected.';
      }
      return '**Leak Finder Report:**\n${leaks.map((l) => '• **${l.title}** — ${l.detail} (Est. annual impact: ${Formatters.currency(l.annualImpact)})').join('\n')}';
    }

    return null;
  }

  /// Debt Payoff Planner: Avalanche vs Snowball
  static List<DebtPayoffPlan> compareDebtStrategies({
    required List<DebtItem> debts,
    double extraMonthlyPayment = 0,
  }) {
    if (debts.isEmpty) return [];

    DebtPayoffPlan simulate(String name, List<DebtItem> ordered) {
      final balances = [for (final d in ordered) d.balance];
      final aprs = [for (final d in ordered) d.aprPercent / 100 / 12];
      final mins = [for (final d in ordered) max(100.0, d.minMonthlyPayment)];

      int months = 0;
      double totalInterest = 0;
      while (balances.any((b) => b > 0.5) && months < 360) {
        months++;
        double extraPool = extraMonthlyPayment;
        for (int i = 0; i < balances.length; i++) {
          if (balances[i] <= 0) {
            extraPool += mins[i];
            continue;
          }
          final interest = balances[i] * aprs[i];
          totalInterest += interest;
          balances[i] += interest;
          final pay = min(balances[i], mins[i]);
          balances[i] -= pay;
        }
        for (int i = 0; i < balances.length && extraPool > 0; i++) {
          if (balances[i] > 0) {
            final pay = min(balances[i], extraPool);
            balances[i] -= pay;
            extraPool -= pay;
          }
        }
      }

      return DebtPayoffPlan(
        strategy: name,
        monthsToFree: months,
        totalInterestPaid: totalInterest,
        payoffOrder: ordered.map((d) => d.title).toList(),
      );
    }

    final avalanche = [...debts]..sort((a, b) => b.aprPercent.compareTo(a.aprPercent));
    final snowball = [...debts]..sort((a, b) => a.balance.compareTo(b.balance));

    return [
      simulate('Avalanche (Highest Interest First)', avalanche),
      simulate('Snowball (Smallest Balance First)', snowball),
    ];
  }

  /// Newton-Raphson XIRR solver for dated cashflows (investments negative, current value positive)
  static double? calculateXirr(List<({DateTime date, double amount})> cashflows) {
    if (cashflows.length < 2) return null;
    final hasPos = cashflows.any((c) => c.amount > 0);
    final hasNeg = cashflows.any((c) => c.amount < 0);
    if (!hasPos || !hasNeg) return null;

    final sorted = [...cashflows]..sort((a, b) => a.date.compareTo(b.date));
    final t0 = sorted.first.date;

    double npv(double r) {
      double sum = 0;
      for (final c in sorted) {
        final years = c.date.difference(t0).inDays / 365.0;
        sum += c.amount / pow(1 + r, years);
      }
      return sum;
    }

    double dNpv(double r) {
      double sum = 0;
      for (final c in sorted) {
        final years = c.date.difference(t0).inDays / 365.0;
        if (years == 0) continue;
        sum -= years * c.amount / pow(1 + r, years + 1);
      }
      return sum;
    }

    double rate = 0.12;
    for (int i = 0; i < 60; i++) {
      final f = npv(rate);
      final df = dNpv(rate);
      if (df.abs() < 1e-10) break;
      final next = (rate - f / df).clamp(-0.95, 10.0);
      if ((next - rate).abs() < 1e-6) return next * 100;
      rate = next;
    }
    return rate * 100;
  }

  /// Tested Indian Income Tax comparator (FY 2025-26 & FY 2026-27+).
  /// From 1 April 2026 (FY 2026-27), old 80C maps to Section 123 (Old Regime only, max ₹1.5L).
  static TaxComparisonResult compareTaxRegimes({
    required int fyStartYear, // 2025 or 2026
    required double salaryIncome,
    required double bankInterestAndOther,
    required double sec80cOr123Deduction,
    required double sec80dHealthDeduction,
    required double hraOrOtherDeductions,
    required double tdsDeducted,
    double aisReportedIncome = 0,
    double form26asTds = 0,
    bool hasCapitalGainsOrBusiness = false,
  }) {
    final gross = salaryIncome + bankInterestAndOther;
    final secLabel = fyStartYear >= 2026
        ? 'Section 123 (ex-80C, Old Regime only)'
        : 'Section 80C (Old Regime)';

    final capped123 = sec80cOr123Deduction.clamp(0.0, 150000.0);
    final capped80d = sec80dHealthDeduction.clamp(0.0, 75000.0);

    // Old Regime: ₹50k standard deduction for salary + 123/80C + 80D + HRA
    final oldStd = salaryIncome > 0 ? min(50000.0, salaryIncome) : 0.0;
    final oldTaxable =
        max(0.0, gross - oldStd - capped123 - capped80d - hraOrOtherDeductions);

    // New Regime: ₹75k standard deduction for salary
    final newStd = salaryIncome > 0 ? min(75000.0, salaryIncome) : 0.0;
    final newTaxable = max(0.0, gross - newStd);

    double calcOldSlab(double t) {
      double tax = 0;
      if (t <= 500000) return 0; // 87A rebate up to ₹5L
      if (t > 250000) tax += (min(t, 500000) - 250000) * 0.05;
      if (t > 500000) tax += (min(t, 1000000) - 500000) * 0.20;
      if (t > 1000000) tax += (t - 1000000) * 0.30;
      return tax * 1.04;
    }

    double calcNewSlab(double t) {
      // Budget 2025/2026 New Regime slabs (0-4L:0%, 4-8L:5%, 8-12L:10%, 12-16L:15%, 16-20L:20%, 20-24L:25%, >24L:30%)
      if (t <= 1200000) return 0; // 87A rebate up to ₹12L taxable
      double tax = 0;
      final slabs = [
        (400000.0, 800000.0, 0.05),
        (800000.0, 1200000.0, 0.10),
        (1200000.0, 1600000.0, 0.15),
        (1600000.0, 2000000.0, 0.20),
        (2000000.0, 2400000.0, 0.25),
      ];
      for (final s in slabs) {
        if (t > s.$1) tax += (min(t, s.$2) - s.$1) * s.$3;
      }
      if (t > 2400000) tax += (t - 2400000) * 0.30;
      return tax * 1.04;
    }

    final oldTax = calcOldSlab(oldTaxable);
    final newTax = calcNewSlab(newTaxable);
    final recommended = newTax <= oldTax ? 'New Regime' : 'Old Regime';
    final savings = (oldTax - newTax).abs();

    final itrForm = hasCapitalGainsOrBusiness
        ? 'ITR-2 / ITR-3 (Consult a CA for capital gains / business audit)'
        : (gross <= 5000000 ? 'ITR-1 (Sahaj)' : 'ITR-2');

    final flags = <String>[];
    if (aisReportedIncome > 0 && (aisReportedIncome - gross).abs() > 500) {
      flags.add(
        'AIS Mismatch: AIS shows ${Formatters.currency(aisReportedIncome)} vs declared ${Formatters.currency(gross)}.',
      );
    }
    if (form26asTds > 0 && (form26asTds - tdsDeducted).abs() > 100) {
      flags.add(
        'Form 26AS TDS Mismatch: 26AS shows ${Formatters.currency(form26asTds)} vs entered ${Formatters.currency(tdsDeducted)}.',
      );
    }
    if (hasCapitalGainsOrBusiness) {
      flags.add(
        'Capital gains / business income detected: verify schedules with a qualified Chartered Accountant before filing.',
      );
    }

    return TaxComparisonResult(
      assessmentStartYear: fyStartYear,
      section80cLabel: secLabel,
      grossIncome: gross,
      oldTaxableIncome: oldTaxable,
      newTaxableIncome: newTaxable,
      oldRegimeTax: oldTax,
      newRegimeTax: newTax,
      recommendedRegime: recommended,
      savings: savings,
      suggestedItrForm: itrForm,
      mismatchFlags: flags,
    );
  }

  /// Sec 208 Indian Advance Tax Schedule: 15 Jun (15%), 15 Sep (45%), 15 Dec (75%), 15 Mar (100%)
  static AdvanceTaxPlan calculateAdvanceTax({
    required double estimatedAnnualTax,
    required double tdsDeducted,
    int fyStartYear = 2026,
    DateTime? nowOverride,
  }) {
    final now = nowOverride ?? DateTime.now();
    final netPayable = max(0.0, estimatedAnnualTax - tdsDeducted);
    final applicable = netPayable >= 10000;

    final specs = [
      ('Q1 · 15 Jun', DateTime(fyStartYear, 6, 15), 15),
      ('Q2 · 15 Sep', DateTime(fyStartYear, 9, 15), 45),
      ('Q3 · 15 Dec', DateTime(fyStartYear, 12, 15), 75),
      ('Q4 · 15 Mar', DateTime(fyStartYear + 1, 3, 15), 100),
    ];

    double prevCum = 0;
    final installments = <AdvanceTaxInstallment>[];
    AdvanceTaxInstallment? nextUp;

    for (final s in specs) {
      final cum = netPayable * (s.$3 / 100.0);
      final inc = max(0.0, cum - prevCum);
      prevCum = cum;
      final isPast = s.$2.isBefore(DateTime(now.year, now.month, now.day));
      final item = AdvanceTaxInstallment(
        label: s.$1,
        dueDate: s.$2,
        cumulativePercent: s.$3,
        cumulativeDue: cum,
        installmentDue: inc,
        isPast: isPast,
      );
      installments.add(item);
      if (!isPast && nextUp == null) nextUp = item;
    }

    final reminder = !applicable
        ? 'No advance tax required (net tax after TDS is below ₹10,000).'
        : (nextUp != null
            ? 'Next due ${nextUp.label}: ${Formatters.currency(nextUp.installmentDue)} (${nextUp.cumulativePercent}% cumulative)'
            : 'All FY installments due — finalize self-assessment before filing.');

    return AdvanceTaxPlan(
      estimatedAnnualTax: estimatedAnnualTax,
      tdsAlreadyDeducted: tdsDeducted,
      netTaxPayable: netPayable,
      advanceTaxApplicable: applicable,
      installments: installments,
      nextDueReminder: reminder,
    );
  }

  /// Complete Pro Professional analytics: P&L, 44AD/44ADA, GST GSTR-1/3B + limit alert,
  /// TDS vs 26AS matching, Claimable receipts audit, Asset depreciation & Business 30d cashflow.
  static BusinessBooksSummary analyzeBusinessBooks({
    required List<TransactionItem> transactions,
    required List<InvoiceItem> invoices,
    required List<AssetItem> assets,
    required List<RecurringRule> rules,
    double form26asTds = 0,
    double gstThreshold = 2000000,
    DateTime? nowOverride,
  }) {
    final now = nowOverride ?? DateTime.now();
    final bizTx = transactions
        .where((t) => (t.isBusiness || t.ledgerScope == 'business') && !t.isTransfer)
        .toList();

    final ledgerBizInc = bizTx
        .where((t) => t.type == TransactionType.income)
        .fold<double>(0, (s, t) => s + t.amount);
    final paidInvoicesSubtotal = invoices
        .where((i) => i.status == 'paid')
        .fold<double>(0, (s, i) => s + i.subtotal);
    final bizIncome = max(ledgerBizInc, paidInvoicesSubtotal);

    final bizExpensesList =
        bizTx.where((t) => t.type == TransactionType.expense).toList();
    final bizExpense = bizExpensesList.fold<double>(0, (s, t) => s + t.amount);

    final claimableTotal = bizExpensesList
        .where((t) =>
            (t.receiptPath != null && t.receiptPath!.isNotEmpty) ||
            t.taxTag == 'GST_INPUT' ||
            t.note.toLowerCase().contains('gst') ||
            t.note.toLowerCase().contains('invoice'))
        .fold<double>(0, (s, t) => s + t.amount);

    final missingReceipts = bizExpensesList
        .where((t) =>
            (t.receiptPath == null || t.receiptPath!.isEmpty) &&
            t.amount >= 500)
        .toList();

    double totalCost = 0;
    double totalWdv = 0;
    double annualDep = 0;
    for (final a in assets) {
      totalCost += a.purchaseCost;
      final wdv = a.currentBookValue(now);
      totalWdv += wdv;
      annualDep += a.purchaseCost * (a.depreciationRatePercent / 100.0);
    }

    final actualNet = bizIncome - bizExpense - annualDep;
    final p44Ada = bizIncome * 0.50;
    final p44Ad6 = bizIncome * 0.06;
    final p44Ad8 = bizIncome * 0.08;

    final String bestHint;
    if (bizIncome <= 0) {
      bestHint = 'Tag business income or create invoices to compare Actual P&L vs Sec 44AD/44ADA.';
    } else if (actualNet < p44Ada) {
      bestHint =
          'Actual Books Profit (${Formatters.currency(actualNet)}) is lower than 44ADA 50% (${Formatters.currency(p44Ada)}) — maintaining audited books & receipts saves tax.';
    } else {
      bestHint =
          'Presumptive 44ADA (50% = ${Formatters.currency(p44Ada)}) or 44AD (6-8%) yields lower taxable profit than Actual P&L (${Formatters.currency(actualNet)}).';
    }

    final gstOutput = invoices.fold<double>(0, (s, i) => s + i.gstAmount);
    final gstInputTx = bizExpensesList
        .where((t) => t.taxTag == 'GST_INPUT')
        .fold<double>(0, (s, t) => s + (t.amount * 0.18 / 1.18));
    final gstNet = max(0.0, gstOutput - gstInputTx);

    final invoiceTurnover = invoices.fold<double>(0, (s, i) => s + i.subtotal);
    final annualizedTurnover = max(bizIncome, invoiceTurnover);
    String? gstAlert;
    if (annualizedTurnover >= gstThreshold) {
      gstAlert =
          'GST Registration Mandatory: Turnover (${Formatters.currency(annualizedTurnover)}) crossed ${Formatters.currency(gstThreshold)} threshold.';
    } else if (annualizedTurnover >= gstThreshold * 0.8) {
      gstAlert =
          'Approaching GST Threshold: At ${(annualizedTurnover / gstThreshold * 100).round()}% of ${Formatters.currency(gstThreshold)} limit.';
    }

    final tdsInv = invoices.fold<double>(0, (s, i) => s + i.tdsAmount);
    final tdsLed = bizTx
        .where((t) => t.taxTag == 'TDS')
        .fold<double>(0, (s, t) => s + t.amount * 0.10);
    final totalBookTds = tdsInv + tdsLed;
    final tdsVariance = (totalBookTds - form26asTds).abs();
    final tdsMatched = form26asTds == 0 || tdsVariance <= 100;

    final horizon = now.add(const Duration(days: 30));
    final unpaidDue30d = invoices
        .where((i) => i.status != 'paid' && !i.dueDate.isAfter(horizon))
        .fold<double>(0, (s, i) => s + i.netReceivable);
    final recurringBizOut = rules
        .where((r) =>
            r.isActive &&
            r.type == TransactionType.expense &&
            !r.nextDueDate.isAfter(horizon))
        .fold<double>(0, (s, r) => s + r.amount * 0.25);
    final forecastNet = (bizIncome - bizExpense) + unpaidDue30d - recurringBizOut;

    return BusinessBooksSummary(
      businessIncome: bizIncome,
      businessExpense: bizExpense,
      claimableExpenseTotal: claimableTotal,
      missingReceiptExpenses: missingReceipts,
      annualDepreciation: annualDep,
      totalAssetCost: totalCost,
      totalAssetWdv: totalWdv,
      actualNetProfit: actualNet,
      presumptive44AdaProfit: p44Ada,
      presumptive44Ad6PctProfit: p44Ad6,
      presumptive44Ad8PctProfit: p44Ad8,
      bestBookHint: bestHint,
      gstOutputCollected: gstOutput,
      gstInputCredit: gstInputTx,
      gstNetPayable: gstNet,
      annualizedTurnover: annualizedTurnover,
      gstLimitThreshold: gstThreshold,
      gstLimitAlert: gstAlert,
      tdsFromInvoices: tdsInv,
      tdsFromLedger: tdsLed,
      totalBookTds: totalBookTds,
      form26asTds: form26asTds,
      tdsVariance: tdsVariance,
      tdsMatched: tdsMatched,
      unpaidReceivables30d: unpaidDue30d,
      businessForecast30dNet: forecastNet,
      businessCashflowNote:
          '30-day projection includes ${Formatters.currency(unpaidDue30d)} pending client invoices due within 30 days.',
    );
  }

  /// Parses Form 16, AIS JSON, or Form 26AS CSV/PDF locally on device.
  static ImportedTaxDocData parseTaxDocumentBytes(
    List<int> bytes,
    String fileName,
  ) {
    final lowerName = fileName.toLowerCase();
    String text;

    if (lowerName.endsWith('.pdf')) {
      final rawLatin = latin1.decode(bytes, allowInvalid: true);
      final buf = StringBuffer();
      final streamRegex = RegExp(r'stream\r?\n([\s\S]*?)\r?\nendstream');
      for (final m in streamRegex.allMatches(rawLatin)) {
        String decoded = m.group(1) ?? '';
        try {
          decoded = latin1.decode(zlib.decode(latin1.encode(decoded)), allowInvalid: true);
        } catch (_) {}
        for (final tm in RegExp(r'\(([^()]{1,140})\)').allMatches(decoded)) {
          buf.write('${tm.group(1)} ');
        }
        buf.writeln();
      }
      text = buf.isNotEmpty ? buf.toString() : rawLatin;
    } else {
      text = utf8.decode(bytes, allowMalformed: true);
    }

    final trimmed = text.trim();
    if (lowerName.endsWith('.json') || trimmed.startsWith('{') || trimmed.startsWith('[')) {
      try {
        final decoded = jsonDecode(trimmed);
        double? findNum(dynamic node, List<String> keys) {
          if (node is Map) {
            for (final entry in node.entries) {
              final k = entry.key.toString().toLowerCase();
              if (keys.any((target) => k.contains(target)) && entry.value is num) {
                return (entry.value as num).toDouble();
              }
              final nested = findNum(entry.value, keys);
              if (nested != null) return nested;
            }
          } else if (node is List) {
            for (final item in node) {
              final nested = findNum(item, keys);
              if (nested != null) return nested;
            }
          }
          return null;
        }

        final sal = findNum(decoded, ['salary', 'grosssalary', '17(1)']);
        final interest = findNum(decoded, ['interest', 'otherincome', 'dividend']);
        final aisTot = findNum(decoded, ['aisincome', 'totalincome', 'grossincome', 'reportedincome']) ??
            ((sal ?? 0) + (interest ?? 0) > 0 ? (sal ?? 0) + (interest ?? 0) : null);
        final tds = findNum(decoded, ['tds', 'taxdeducted', '26as']);

        return ImportedTaxDocData(
          sourceType: 'AIS',
          salaryIncome: sal,
          otherIncome: interest,
          aisReportedIncome: aisTot,
          form26asTds: tds,
          tdsDeducted: tds,
          note: 'Parsed AIS JSON locally from $fileName',
        );
      } catch (_) {}
    }

    double? extractAfter(List<RegExp> patterns) {
      for (final p in patterns) {
        final m = p.firstMatch(text);
        if (m != null && m.groupCount >= 1) {
          final v = double.tryParse(m.group(1)!.replaceAll(',', '').trim());
          if (v != null && v > 0) return v;
        }
      }
      return null;
    }

    final salary = extractAfter([
      RegExp(r'(?:gross\s*salary|section\s*17\(1\)|total\s*salary)[^0-9]{0,30}([0-9][0-9,]+(?:\.[0-9]{1,2})?)', caseSensitive: false),
    ]);
    final interest = extractAfter([
      RegExp(r'(?:bank\s*interest|interest\s*income|other\s*income|savings\s*interest)[^0-9]{0,30}([0-9][0-9,]+(?:\.[0-9]{1,2})?)', caseSensitive: false),
    ]);
    final tds = extractAfter([
      RegExp(r'(?:total\s*tds|tax\s*deducted|tds\s*deposited|form\s*26as\s*tds)[^0-9]{0,30}([0-9][0-9,]+(?:\.[0-9]{1,2})?)', caseSensitive: false),
    ]);
    final s123 = extractAfter([
      RegExp(r'(?:section\s*123|80c|deduction\s*under\s*chapter\s*vi-a)[^0-9]{0,30}([0-9][0-9,]+(?:\.[0-9]{1,2})?)', caseSensitive: false),
    ]);
    final s80d = extractAfter([
      RegExp(r'(?:80d|health\s*insurance)[^0-9]{0,30}([0-9][0-9,]+(?:\.[0-9]{1,2})?)', caseSensitive: false),
    ]);

    final is26as = lowerName.contains('26as') || text.toLowerCase().contains('form 26as');
    final isAis = lowerName.contains('ais') || text.toLowerCase().contains('annual information statement');
    final kind = is26as ? 'Form 26AS' : (isAis ? 'AIS' : 'Form 16');

    return ImportedTaxDocData(
      sourceType: kind,
      salaryIncome: salary,
      otherIncome: interest,
      tdsDeducted: tds,
      sec123Or80c: s123,
      sec80d: s80d,
      aisReportedIncome: isAis ? (salary ?? 0) + (interest ?? 0) : null,
      form26asTds: is26as ? tds : null,
      note: 'Imported $kind locally from $fileName',
    );
  }
}
