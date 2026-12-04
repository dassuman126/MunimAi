import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:munim_ai/core/theme/app_theme.dart';
import 'package:munim_ai/data/services/ai_provider.dart';
import 'package:munim_ai/data/services/bank_statement_import_service.dart';
import 'package:munim_ai/data/services/smart_parser_service.dart';
import 'package:munim_ai/domain/models/finance_models.dart';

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
}
