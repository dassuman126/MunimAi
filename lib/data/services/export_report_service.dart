import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/utils/formatters.dart';
import '../../domain/models/advanced_models.dart';
import '../../domain/models/finance_models.dart';
import 'accountant_engine.dart';

class ExportReportService {
  static Future<void> exportCsvAndShare({
    required List<TransactionItem> transactions,
    required Map<String, CategoryItem> categoryMap,
    required Map<String, AccountItem> accountMap,
  }) async {
    final buf = StringBuffer()
      ..writeln('Date,Type,Category,Merchant,Amount,PaymentMode,Account,Note');
    for (final t in transactions) {
      final cat = categoryMap[t.categoryId]?.name ?? 'Other';
      final acc = accountMap[t.accountId]?.name ?? 'Account';
      final cleanNote = t.note.replaceAll('"', '""');
      final cleanMerch = t.merchant.replaceAll('"', '""');
      buf.writeln(
        '${Formatters.fullDate(t.date)},${t.type.name},"$cat","$cleanMerch",${t.amount.toStringAsFixed(2)},${t.paymentMode.name},"$acc","$cleanNote"',
      );
    }

    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/munim_ai_ledger_${DateTime.now().millisecondsSinceEpoch}.csv');
    await file.writeAsString(buf.toString());
    await Share.shareXFiles([XFile(file.path)], text: 'MunimAI Expense & Income Backup (CSV)');
  }

  static Future<void> generateAndPreviewMonthlyPdf({
    required FinancialContextSummary summary,
    required List<TransactionItem> monthTransactions,
    required Map<String, CategoryItem> categoryMap,
  }) async {
    final doc = pw.Document();
    final savings = summary.totalIncome - summary.totalExpense;
    final savingsRate = summary.totalIncome > 0
        ? (savings / summary.totalIncome * 100).toStringAsFixed(1)
        : '0.0';

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        build: (context) => [
          pw.Container(
            padding: const pw.EdgeInsets.all(16),
            decoration: pw.BoxDecoration(
              color: PdfColor.fromHex('#0F9D75'),
              borderRadius: pw.BorderRadius.circular(12),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'MunimAI Monthly Financial Report',
                      style: pw.TextStyle(
                        color: PdfColors.white,
                        fontSize: 20,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.SizedBox(height: 4),
                    pw.Text(
                      summary.monthLabel,
                      style: const pw.TextStyle(color: PdfColors.white, fontSize: 12),
                    ),
                  ],
                ),
                pw.Text(
                  'Net Worth: Rs.${summary.netWorth.toStringAsFixed(0)}',
                  style: pw.TextStyle(
                    color: PdfColors.white,
                    fontSize: 14,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 16),
          pw.Row(
            children: [
              _pdfStatBox('Income', 'Rs.${summary.totalIncome.toStringAsFixed(0)}'),
              pw.SizedBox(width: 10),
              _pdfStatBox('Expense', 'Rs.${summary.totalExpense.toStringAsFixed(0)}'),
              pw.SizedBox(width: 10),
              _pdfStatBox('Savings ($savingsRate%)', 'Rs.${savings.toStringAsFixed(0)}'),
            ],
          ),
          pw.SizedBox(height: 20),
          pw.Text(
            'Category Breakdown',
            style: pw.TextStyle(fontSize: 15, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 8),
          pw.TableHelper.fromTextArray(
            headers: ['Category', 'Amount (INR)', '% of Expense'],
            data: summary.categoryTotals.entries.map((e) {
              final pct = summary.totalExpense > 0
                  ? (e.value / summary.totalExpense * 100).toStringAsFixed(1)
                  : '0.0';
              return [e.key, 'Rs.${e.value.toStringAsFixed(0)}', '$pct%'];
            }).toList(),
          ),
          pw.SizedBox(height: 18),
          pw.Text(
            'MunimAI Accountant Recommendations',
            style: pw.TextStyle(fontSize: 15, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 6),
          pw.Bullet(text: 'Target 50% Needs / 30% Wants / 20% Savings & Investments.'),
          if (summary.overBudgetAlerts.isNotEmpty)
            ...summary.overBudgetAlerts.map((a) => pw.Bullet(text: 'Budget Watch: $a')),
          if (summary.upcomingBills.isNotEmpty)
            ...summary.upcomingBills.map((b) => pw.Bullet(text: 'Upcoming Bill: $b')),
          pw.SizedBox(height: 18),
          pw.Text(
            'Recent Transactions (${monthTransactions.length})',
            style: pw.TextStyle(fontSize: 15, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 8),
          pw.TableHelper.fromTextArray(
            headers: ['Date', 'Merchant / Note', 'Category', 'Type', 'Amount'],
            data: monthTransactions.take(25).map((t) {
              return [
                Formatters.shortDate(t.date),
                t.merchant.isNotEmpty ? t.merchant : t.note,
                categoryMap[t.categoryId]?.name ?? 'Other',
                t.type.name.toUpperCase(),
                'Rs.${t.amount.toStringAsFixed(0)}',
              ];
            }).toList(),
          ),
        ],
      ),
    );

    await Printing.layoutPdf(onLayout: (format) async => doc.save());
  }

  static pw.Widget _pdfStatBox(String label, String value) {
    return pw.Expanded(
      child: pw.Container(
        padding: const pw.EdgeInsets.all(12),
        decoration: pw.BoxDecoration(
          border: pw.Border.all(color: PdfColors.grey300),
          borderRadius: pw.BorderRadius.circular(8),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(label, style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
            pw.SizedBox(height: 4),
            pw.Text(value, style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
          ],
        ),
      ),
    );
  }

  /// CA Year-End Pack PDF (P&L, 44AD/44ADA, GST GSTR-1/3B, TDS 26AS, Advance Tax, Assets, ITR Prep)
  static Future<void> generateAndShareCaYearEndPack({
    required BusinessBooksSummary business,
    required TaxComparisonResult taxResult,
    required AdvanceTaxPlan advanceTax,
    required List<InvoiceItem> invoices,
    required List<AssetItem> assets,
  }) async {
    final doc = pw.Document();
    final fyLabel =
        'FY ${taxResult.assessmentStartYear}-${(taxResult.assessmentStartYear + 1) % 100}';

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        build: (_) => [
          pw.Container(
            padding: const pw.EdgeInsets.all(16),
            decoration: pw.BoxDecoration(
              color: PdfColor.fromHex('#5B5BD6'),
              borderRadius: pw.BorderRadius.circular(10),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'MunimAI — CA Year-End & ITR Audit Pack ($fyLabel)',
                  style: pw.TextStyle(
                    color: PdfColors.white,
                    fontSize: 18,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 4),
                pw.Text(
                  'Generated locally on-device · Zero portal passwords or server financial storage',
                  style: const pw.TextStyle(color: PdfColors.white, fontSize: 10),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 14),
          pw.Text('1. Business Profit & Loss vs Presumptive Books',
              style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headers: ['Metric', 'Amount (INR)'],
            data: [
              ['Gross Business Income / Paid Invoices', 'Rs.${business.businessIncome.toStringAsFixed(0)}'],
              ['Direct Business Expenses', 'Rs.${business.businessExpense.toStringAsFixed(0)}'],
              ['Claimable Receipt-Backed Expenses', 'Rs.${business.claimableExpenseTotal.toStringAsFixed(0)}'],
              ['Annual Asset Depreciation', 'Rs.${business.annualDepreciation.toStringAsFixed(0)}'],
              ['Actual Net Profit', 'Rs.${business.actualNetProfit.toStringAsFixed(0)}'],
              ['Sec 44ADA (50% Presumptive)', 'Rs.${business.presumptive44AdaProfit.toStringAsFixed(0)}'],
              ['Sec 44AD (6% Digital / 8% Cash)', 'Rs.${business.presumptive44Ad6PctProfit.toStringAsFixed(0)} / Rs.${business.presumptive44Ad8PctProfit.toStringAsFixed(0)}'],
            ],
          ),
          pw.SizedBox(height: 6),
          pw.Bullet(text: business.bestBookHint),
          if (business.missingReceiptExpenses.isNotEmpty)
            pw.Bullet(
              text:
                  'Audit Alert: ${business.missingReceiptExpenses.length} business expenses >= Rs.500 are missing attached receipts.',
            ),
          pw.SizedBox(height: 12),
          pw.Text('2. GST & TDS (Form 26AS Match) Summary',
              style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headers: ['Schedule', 'Value'],
            data: [
              ['GSTR-1 Outward GST Billed', 'Rs.${business.gstOutputCollected.toStringAsFixed(0)}'],
              ['GSTR-3B Est. Input Tax Credit (ITC)', 'Rs.${business.gstInputCredit.toStringAsFixed(0)}'],
              ['Net GST Payable Estimate', 'Rs.${business.gstNetPayable.toStringAsFixed(0)}'],
              ['Book TDS Receivable (Invoices + Ledger)', 'Rs.${business.totalBookTds.toStringAsFixed(0)}'],
              ['Form 26AS TDS Entered / Imported', 'Rs.${business.form26asTds.toStringAsFixed(0)}'],
              ['TDS Match Status', business.tdsMatched ? 'MATCHED' : 'VARIANCE Rs.${business.tdsVariance.toStringAsFixed(0)}'],
            ],
          ),
          if (business.gstLimitAlert != null) pw.Bullet(text: business.gstLimitAlert!),
          pw.SizedBox(height: 12),
          pw.Text('3. ITR Regime Comparison & Advance Tax',
              style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 6),
          pw.Bullet(text: 'Gross Income: Rs.${taxResult.grossIncome.toStringAsFixed(0)}'),
          pw.Bullet(text: 'Recommended: ${taxResult.recommendedRegime} (New Rs.${taxResult.newRegimeTax.toStringAsFixed(0)} vs Old Rs.${taxResult.oldRegimeTax.toStringAsFixed(0)})'),
          pw.Bullet(text: 'Suggested ITR Form: ${taxResult.suggestedItrForm}'),
          pw.Bullet(text: 'Advance Tax Net Due: Rs.${advanceTax.netTaxPayable.toStringAsFixed(0)} (${advanceTax.nextDueReminder})'),
          if (invoices.isNotEmpty) ...[
            pw.SizedBox(height: 12),
            pw.Text('4. Invoice Register (${invoices.length})',
                style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height: 6),
            pw.TableHelper.fromTextArray(
              headers: ['Invoice #', 'Client', 'Subtotal', 'GST', 'TDS', 'Status'],
              data: invoices
                  .map((i) => [
                        i.invoiceNumber,
                        i.clientName,
                        'Rs.${i.subtotal.toStringAsFixed(0)}',
                        'Rs.${i.gstAmount.toStringAsFixed(0)}',
                        'Rs.${i.tdsAmount.toStringAsFixed(0)}',
                        i.status.toUpperCase(),
                      ])
                  .toList(),
            ),
          ],
          if (assets.isNotEmpty) ...[
            pw.SizedBox(height: 12),
            pw.Text('5. Asset Register & WDV Depreciation (${assets.length})',
                style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height: 6),
            pw.TableHelper.fromTextArray(
              headers: ['Asset', 'Purchase Cost', 'Dep %', 'Current WDV'],
              data: assets
                  .map((a) => [
                        a.name,
                        'Rs.${a.purchaseCost.toStringAsFixed(0)}',
                        '${a.depreciationRatePercent}%',
                        'Rs.${a.currentBookValue(DateTime.now()).toStringAsFixed(0)}',
                      ])
                  .toList(),
            ),
          ],
        ],
      ),
    );

    final bytes = await doc.save();
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/MunimAI_CA_YearEnd_Pack_${taxResult.assessmentStartYear}.pdf');
    await file.writeAsBytes(bytes);
    await Share.shareXFiles(
      [XFile(file.path)],
      text: 'MunimAI CA Year-End & ITR Pack ($fyLabel)',
    );
  }
}
