import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/utils/formatters.dart';
import '../../domain/models/finance_models.dart';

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
}
