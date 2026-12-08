import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:munim_ai/core/theme/app_theme.dart';
import 'package:munim_ai/core/tour/tour_controller.dart';
import 'package:munim_ai/core/tour/tour_finger_pointer.dart';
import 'package:munim_ai/core/widgets/munim_form.dart';
import 'package:munim_ai/core/widgets/munim_logo.dart';
import 'package:munim_ai/core/widgets/munim_robot.dart';
import 'package:munim_ai/data/services/accountant_engine.dart';
import 'package:munim_ai/data/services/ai_provider.dart';
import 'package:munim_ai/data/services/backup_crypto_service.dart';
import 'package:munim_ai/data/services/bank_statement_import_service.dart';
import 'package:munim_ai/data/services/smart_parser_service.dart';
import 'package:munim_ai/domain/models/advanced_models.dart';
import 'package:munim_ai/domain/models/finance_models.dart';
import 'package:munim_ai/features/onboarding/app_tour_screen.dart';
import 'package:munim_ai/features/onboarding/splash_screen.dart';
import 'package:munim_ai/providers/finance_provider.dart';
import 'package:munim_ai/providers/settings_provider.dart';

class _TestFinanceNotifier extends StateNotifier<FinanceState>
    implements FinanceNotifier {
  _TestFinanceNotifier()
      : super(FinanceState(isLoading: false, selectedMonth: DateTime(2026, 12, 1)));

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _TestSettingsNotifier extends StateNotifier<SettingsState>
    implements SettingsNotifier {
  _TestSettingsNotifier() : super(const SettingsState());

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

void main() {
  test('SmartParserService parses UPI debit SMS accurately', () {
    final draft = SmartParserService.parse(
      'Rs.450.50 debited from A/c **1234 at Swiggy via UPI',
    );
    expect(draft.amount, 450.50);
    expect(draft.type, TransactionType.expense);
    expect(draft.categoryId, 'cat_food');
    expect(draft.paymentMode, PaymentMode.upi);
    expect(draft.merchant, 'Swiggy');
  });

  test('SmartParserService parses salary credit', () {
    final draft = SmartParserService.parse('Salary credited INR 75,000 to bank a/c');
    expect(draft.amount, 75000);
    expect(draft.type, TransactionType.income);
    expect(draft.categoryId, 'cat_salary');
  });

  test('FreeProvider responds with grounded summary', () async {
    final provider = FreeProvider();
    const summary = FinancialContextSummary(
      monthLabel: 'Dec 2026',
      totalIncome: 75000,
      totalExpense: 30000,
      prevMonthExpense: 28000,
      netWorth: 120000,
      categoryTotals: {'Food & Dining': 6000, 'Rent & Bills': 16500},
      overBudgetAlerts: ['Food & Dining exceeded (120%)'],
      upcomingBills: ['Apartment Rent: ₹16,500'],
      goalsSummary: ['Emergency Fund: ₹1,15,000 / ₹2,00,000'],
      anomalyAlerts: [],
    );

    final reply = await provider.sendMessage(
      prompt: 'Where did I overspend?',
      summary: summary,
      history: const [],
    );
    expect(reply, contains('30,000'));
    expect(reply, contains('Food & Dining'));
  });

  testWidgets('AiInsightCard renders with gradient', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(
          body: AiInsightCard(message: 'MunimAI Test Insight'),
        ),
      ),
    );
    expect(find.text('MunimAI Test Insight'), findsOneWidget);
  });

  test('Voice command parser detects subscription, income, expense & fetch', () {
    final sub = SmartParserService.parseVoiceOrCommand(
      'Add Netflix subscription 649 monthly on credit card',
    );
    expect(sub.intent, VoiceCommandIntent.addSubscription);
    expect(sub.draft?.amount, 649);
    expect(sub.draft?.recurringInterval, RecurringInterval.monthly);
    expect(sub.draft?.paymentMode, PaymentMode.card);

    final inc = SmartParserService.parseVoiceOrCommand(
      'Add 75000 salary income to bank',
    );
    expect(inc.intent, VoiceCommandIntent.addIncome);
    expect(inc.draft?.amount, 75000);

    final fetch = SmartParserService.parseVoiceOrCommand(
      'Fetch my last 5 UPI transactions',
    );
    expect(fetch.intent, VoiceCommandIntent.fetchTransactions);
    expect(fetch.filterMode, PaymentMode.upi);
    expect(fetch.limit, 5);
  });

  test('Bill OCR parser extracts grand total and merchant', () {
    const sampleOcr = '''
    SWIGGY INSTAMART
    GSTIN 29ABCDE1234F1Z5
    Milk 60.00
    Bread 45.00
    Grand Total: Rs. 585.50
    Paid via UPI
    ''';
    final draft = SmartParserService.parseReceiptText(sampleOcr);
    expect(draft.amount, 585.50);
    expect(draft.merchant, contains('SWIGGY'));
    expect(draft.paymentMode, PaymentMode.upi);
  });

  test('BankStatementImportService parses SBI nationalized bank CSV', () {
    const csvSample = '''
Account Name: Demo User
State Bank of India
Txn Date,Value Date,Description,Ref No,Debit,Credit,Balance
01/12/2026,01/12/2026,NEFT/SALARY CREDIT,,0,75000.00,160000.00
02/12/2026,02/12/2026,UPI/123456/SWIGGY/okicici,,450.00,0,159550.00
''';
    final res = BankStatementImportService.instance.parseBytes(
      bytes: utf8.encode(csvSample),
      fileName: 'sbi_statement.csv',
      extension: 'csv',
    );
    expect(res.detectedBank, 'State Bank of India (SBI)');
    expect(res.rows.length, 2);
    expect(res.rows[0].type, TransactionType.income);
    expect(res.rows[0].amount, 75000);
    expect(res.rows[1].type, TransactionType.expense);
    expect(res.rows[1].amount, 450);
    expect(res.rows[1].paymentMode, PaymentMode.upi);
  });

  test('BackupCryptoService encrypts and decrypts payloads with AES-256-GCM', () async {
    final original = {
      'version': 3,
      'transactions': [
        {'id': 't1', 'amount': 1250.0, 'merchant': 'Zepto'},
      ],
    };

    final envelope = await BackupCryptoService.instance.encryptPayload(
      original,
      'MunimSecret#2026',
    );
    expect(BackupCryptoService.instance.isEncryptedEnvelope(envelope), isTrue);
    expect(envelope['format'], BackupCryptoService.formatTag);
    expect(jsonEncode(envelope).contains('Zepto'), isFalse);

    final decrypted = await BackupCryptoService.instance.decryptPayload(
      envelope,
      'MunimSecret#2026',
    );
    expect(decrypted['version'], 3);
    expect((decrypted['transactions'] as List).first['merchant'], 'Zepto');

    expect(
      () => BackupCryptoService.instance.decryptPayload(envelope, 'WrongPass'),
      throwsException,
    );

    final legacyPlain = {'version': 1, 'transactions': []};
    final legacyOut = await BackupCryptoService.instance.decryptPayload(legacyPlain, null);
    expect(legacyOut['version'], 1);
  });

  test('SmartParserService supports Hindi/Bengali keywords and learnedRules override', () {
    final hindi = SmartParserService.parse('khana 280 paid via upi');
    expect(hindi.amount, 280);
    expect(hindi.categoryId, 'cat_food');

    final bengali = SmartParserService.parse('mudikhana bazaar 640 cash');
    expect(bengali.amount, 640);
    expect(bengali.categoryId, 'cat_groceries');

    final med = SmartParserService.parse('dawai osudh 320');
    expect(med.amount, 320);
    expect(med.categoryId, 'cat_health');

    final overridden = SmartParserService.parse(
      'Rs 999 paid to CustomMart via UPI',
      learnedRules: {'custommart': 'cat_business'},
    );
    expect(overridden.categoryId, 'cat_business');
  });

  test('AccountantEngine SafeToSpend, Forecast, Reconciliation, and LeakFinder', () {
    final accounts = [
      const AccountItem(
        id: 'acc_bank',
        name: 'SBI Savings',
        kind: 'Bank',
        initialBalance: 20000,
        colorValue: 0xFF000000,
        iconName: 'bank',
      ),
      const AccountItem(
        id: 'acc_cc',
        name: 'HDFC Card',
        kind: 'Credit Card',
        initialBalance: 0,
        colorValue: 0xFF000000,
        iconName: 'card',
      ),
    ];

    final now = DateTime(2026, 12, 20);
    final transactions = [
      TransactionItem(
        id: 'tx1',
        amount: 2000,
        type: TransactionType.expense,
        categoryId: 'cat_food',
        accountId: 'acc_bank',
        note: 'Swiggy order',
        merchant: 'Swiggy',
        date: DateTime(2026, 12, 5, 10, 0),
        paymentMode: PaymentMode.upi,
        createdAt: now,
      ),
      TransactionItem(
        id: 'tx_dup',
        amount: 2000,
        type: TransactionType.expense,
        categoryId: 'cat_food',
        accountId: 'acc_bank',
        note: 'Swiggy duplicate',
        merchant: 'Swiggy',
        date: DateTime(2026, 12, 5, 11, 0),
        paymentMode: PaymentMode.upi,
        createdAt: now,
      ),
      TransactionItem(
        id: 'tx_fee',
        amount: 500,
        type: TransactionType.expense,
        categoryId: 'cat_other',
        accountId: 'acc_bank',
        note: 'credit card late fee charged',
        merchant: 'HDFC Bank',
        date: DateTime(2026, 12, 6),
        paymentMode: PaymentMode.bank,
        createdAt: now,
      ),
      TransactionItem(
        id: 'tx_xfer',
        amount: 5000,
        type: TransactionType.expense,
        categoryId: 'cat_other',
        accountId: 'acc_bank',
        note: 'self transfer to cc',
        merchant: 'Self Transfer',
        date: DateTime(2026, 12, 7),
        paymentMode: PaymentMode.bank,
        createdAt: now,
        isTransfer: true,
        transferAccountId: 'acc_cc',
      ),
    ];

    final rules = [
      RecurringRule(
        id: 'r_rent',
        title: 'Apartment Rent',
        amount: 10000,
        type: TransactionType.expense,
        categoryId: 'cat_rent',
        accountId: 'acc_bank',
        paymentMode: PaymentMode.bank,
        interval: RecurringInterval.monthly,
        nextDueDate: DateTime(2026, 12, 25),
      ),
      RecurringRule(
        id: 'r_big',
        title: 'Annual Insurance',
        amount: 15000,
        type: TransactionType.expense,
        categoryId: 'cat_other',
        accountId: 'acc_bank',
        paymentMode: PaymentMode.bank,
        interval: RecurringInterval.yearly,
        nextDueDate: DateTime(2026, 12, 28),
      ),
    ];

    final safe = AccountantEngine.calculateSafeToSpend(
      accounts: accounts,
      transactions: transactions,
      rules: [rules.first],
      currentBudgets: const [],
      nowOverride: now,
    );
    // Liquid: 20000 - (2000 + 2000 + 500 + 5000) = 10500; minus 10000 upcoming rent = 500; days left Dec 20..31 = 12
    expect(safe.liquidBalance, 10500);
    expect(safe.upcomingBillsTotal, 10000);
    expect(safe.safeTotal, 500);
    expect(safe.daysRemaining, 12);

    final forecast = AccountantEngine.forecastCashFlow(
      accounts: accounts,
      transactions: transactions,
      rules: rules,
      nowOverride: now,
      horizonDays: 15,
    );
    expect(forecast.shortfallDate, isNotNull);
    expect(forecast.warnings, isNotEmpty);

    final recon = AccountantEngine.analyzeLedger(transactions);
    expect(recon.duplicateCandidates.any((t) => t.id == 'tx_dup'), isTrue);
    expect(recon.transferCount, 1);

    final leaks = AccountantEngine.findLeaks(
      transactions: transactions,
      rules: rules,
    );
    expect(leaks.any((l) => l.kind == 'fee'), isTrue);
  });

  test('AccountantEngine Debt Avalanche vs Snowball, XIRR, and FY26 Section 123 Tax', () {
    final debts = [
      const DebtItem(
        id: 'd1',
        title: 'Personal Loan',
        balance: 50000,
        aprPercent: 12,
        minMonthlyPayment: 3000,
      ),
      const DebtItem(
        id: 'd2',
        title: 'Credit Card',
        balance: 80000,
        aprPercent: 36,
        minMonthlyPayment: 4000,
      ),
    ];
    final plans = AccountantEngine.compareDebtStrategies(
      debts: debts,
      extraMonthlyPayment: 3000,
    );
    expect(plans.length, 2);
    expect(plans[0].totalInterestPaid <= plans[1].totalInterestPaid, isTrue);
    expect(plans[0].payoffOrder.first, 'Credit Card');

    final xirr = AccountantEngine.calculateXirr([
      (date: DateTime(2025, 1, 1), amount: -100000),
      (date: DateTime(2026, 1, 1), amount: 112000),
    ]);
    expect(xirr, isNotNull);
    expect(xirr!, closeTo(12.0, 0.25));

    final fy25 = AccountantEngine.compareTaxRegimes(
      fyStartYear: 2025,
      salaryIncome: 1500000,
      bankInterestAndOther: 20000,
      sec80cOr123Deduction: 150000,
      sec80dHealthDeduction: 25000,
      hraOrOtherDeductions: 100000,
      tdsDeducted: 90000,
    );
    expect(fy25.section80cLabel, contains('80C'));

    final fy26 = AccountantEngine.compareTaxRegimes(
      fyStartYear: 2026,
      salaryIncome: 1500000,
      bankInterestAndOther: 20000,
      sec80cOr123Deduction: 150000,
      sec80dHealthDeduction: 25000,
      hraOrOtherDeductions: 100000,
      tdsDeducted: 90000,
      aisReportedIncome: 1600000,
      form26asTds: 85000,
      hasCapitalGainsOrBusiness: true,
    );
    expect(fy26.section80cLabel, contains('Section 123'));
    expect(fy26.suggestedItrForm, contains('ITR-2 / ITR-3'));
    expect(fy26.mismatchFlags.length, 3);
  });

  test('AccountantEngine AdvanceTax, BusinessBooks (P&L/GST/TDS/44ADA), and TaxDoc import', () {
    final adv = AccountantEngine.calculateAdvanceTax(
      estimatedAnnualTax: 120000,
      tdsDeducted: 20000,
      fyStartYear: 2026,
      nowOverride: DateTime(2026, 8, 1),
    );
    expect(adv.netTaxPayable, 100000);
    expect(adv.advanceTaxApplicable, isTrue);
    expect(adv.installments.length, 4);
    expect(adv.installments[0].isPast, isTrue); // 15 Jun < 1 Aug
    expect(adv.installments[1].cumulativeDue, 45000); // 45% by 15 Sep
    expect(adv.installments[1].installmentDue, 30000);

    final now = DateTime(2026, 12, 10);
    final biz = AccountantEngine.analyzeBusinessBooks(
      transactions: [
        TransactionItem(
          id: 'b_exp1',
          amount: 118000,
          type: TransactionType.expense,
          categoryId: 'cat_other',
          accountId: 'acc_bank',
          note: 'Laptop invoice GST',
          merchant: 'Dell India',
          date: now,
          paymentMode: PaymentMode.bank,
          createdAt: now,
          isBusiness: true,
          taxTag: 'GST_INPUT',
          ledgerScope: 'business',
        ),
      ],
      invoices: [
        InvoiceItem(
          id: 'inv1',
          invoiceNumber: 'INV-1',
          clientName: 'Acme Pvt Ltd',
          subtotal: 1900000,
          gstPercent: 18,
          tdsPercent: 10,
          status: 'paid',
          dueDate: now.add(const Duration(days: 5)),
          createdAt: now,
        ),
        InvoiceItem(
          id: 'inv2',
          invoiceNumber: 'INV-2',
          clientName: 'Beta Corp',
          subtotal: 200000,
          gstPercent: 18,
          tdsPercent: 10,
          status: 'unpaid',
          dueDate: now.add(const Duration(days: 10)),
          createdAt: now,
        ),
      ],
      assets: [
        AssetItem(
          id: 'ast1',
          name: 'Workstation',
          category: 'Equipment',
          purchaseCost: 100000,
          depreciationRatePercent: 40,
          purchaseDate: now.subtract(const Duration(days: 365)),
        ),
      ],
      rules: const [],
      form26asTds: 210000,
      nowOverride: now,
    );

    expect(biz.gstLimitAlert, isNotNull); // >= 20L threshold
    expect(biz.totalBookTds, 210000); // 190k + 20k
    expect(biz.tdsMatched, isTrue);
    expect(biz.missingReceiptExpenses.length, 1);
    expect(biz.presumptive44AdaProfit, closeTo(1900000 * 0.5, 1));
    expect(biz.unpaidReceivables30d, greaterThan(0));

    final aisJson = utf8.encode(jsonEncode({
      'salaryIncome': 1450000,
      'interestIncome': 42000,
      'totalTds': 98000,
    }));
    final parsedAis = AccountantEngine.parseTaxDocumentBytes(aisJson, 'ais_2026.json');
    expect(parsedAis.sourceType, 'AIS');
    expect(parsedAis.salaryIncome, 1450000);
    expect(parsedAis.otherIncome, 42000);
    expect(parsedAis.tdsDeducted, 98000);
  });

  testWidgets('MunimLogo, SplashScreen callback, and AppTourScreen render cleanly', (tester) async {
    bool finished = false;
    await tester.pumpWidget(
      MaterialApp(
        home: SplashScreen(onFinished: () => finished = true),
      ),
    );
    expect(find.textContaining('Your personal AI accountant'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 3000));
    expect(finished, isTrue);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          financeProvider.overrideWith((_) => _TestFinanceNotifier()),
          settingsProvider.overrideWith((_) => _TestSettingsNotifier()),
        ],
        child: const MaterialApp(home: AppTourScreen()),
      ),
    );
    expect(find.text('MunimAI App Tour'), findsOneWidget);
    expect(find.textContaining('Personal, Family & Business'), findsAtLeastNWidgets(1));
    expect(find.byType(TourFingerPointer), findsOneWidget);
    expect(munimLiveTourSteps.length, greaterThanOrEqualTo(15));

    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: MunimLogo(size: 64))));
    expect(find.byType(MunimLogo), findsOneWidget);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: MunimRobot(size: 100, mood: RobotMood.idle),
        ),
      ),
    );
    expect(find.byType(MunimRobot), findsOneWidget);
    await tester.tap(find.byType(MunimRobot));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 1600));
  });

  testWidgets('Shared MunimForm components render and handle quick amounts', (tester) async {
    final ctrl = TextEditingController();
    bool saved = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: MunimFormSheet(
            title: 'Test Form',
            body: AmountField(controller: ctrl),
            saveBar: SaveBar(
              label: 'Save Entry',
              onSave: () => saved = true,
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('+₹500'));
    await tester.pump();
    expect(ctrl.text, '500');
    await tester.tap(find.text('Save Entry'));
    await tester.pump();
    expect(saved, isTrue);
    ctrl.dispose();
  });

  test('SmartParserService parseVoiceOrCommand safely handles missing amount', () {
    final res = SmartParserService.parseVoiceOrCommand('add coffee expense');
    expect(res.intent, VoiceCommandIntent.chat);
    expect(res.draft?.amount, isNull);
  });

  test('FinanceState.accountBalance credits transfer destination account', () {
    const bank = AccountItem(
      id: 'acc_bank',
      name: 'Bank',
      kind: 'Bank',
      initialBalance: 10000,
      colorValue: 0xFF000000,
      iconName: 'bank',
    );
    const card = AccountItem(
      id: 'acc_card',
      name: 'Credit Card',
      kind: 'Credit Card',
      initialBalance: -3000,
      colorValue: 0xFF000000,
      iconName: 'card',
    );
    final now = DateTime(2026, 12, 8);
    final state = FinanceState(
      isLoading: false,
      selectedMonth: DateTime(2026, 12, 1),
      accounts: const [bank, card],
      transactions: [
        TransactionItem(
          id: 't1',
          amount: 2000,
          type: TransactionType.expense,
          categoryId: 'cat_other',
          accountId: 'acc_bank',
          note: 'Card payment',
          merchant: 'Self Transfer',
          date: now,
          paymentMode: PaymentMode.bank,
          createdAt: now,
          isTransfer: true,
          transferAccountId: 'acc_card',
        ),
      ],
    );
    expect(state.accountBalance(bank), 8000);
    expect(state.accountBalance(card), -1000);
  });

  test('GeminiProvider.extractText parses dynamic decoded JSON without firstOrNull error', () {
    final decoded = jsonDecode(jsonEncode({
      'candidates': [
        {
          'content': {
            'parts': [
              {'text': 'Save 20% monthly.'},
              {'text': 'Review Food budget.'},
            ],
          },
        },
      ],
    })) as Map<String, dynamic>;

    final text = GeminiProvider.extractText(decoded);
    expect(text, 'Save 20% monthly.\nReview Food budget.');
    expect(GeminiProvider.extractText({'candidates': []}), isNull);
  });
}
