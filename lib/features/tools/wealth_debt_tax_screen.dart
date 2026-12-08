import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'package:uuid/uuid.dart';
import '../../core/theme/app_theme.dart';
import '../../core/tour/tour_controller.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/munim_logo.dart';
import '../../data/services/accountant_engine.dart';
import '../../data/services/export_report_service.dart';
import '../../data/services/notification_service.dart';
import '../../domain/models/advanced_models.dart';
import '../../domain/models/finance_models.dart';
import '../../providers/finance_provider.dart';
import '../../providers/settings_provider.dart';

class WealthDebtTaxScreen extends ConsumerStatefulWidget {
  const WealthDebtTaxScreen({super.key});

  @override
  ConsumerState<WealthDebtTaxScreen> createState() =>
      _WealthDebtTaxScreenState();
}

class _WealthDebtTaxScreenState extends ConsumerState<WealthDebtTaxScreen> {
  final _uuid = const Uuid();
  double _extraDebtPayment = 2000;

  // Tax Prep controllers
  int _fyStartYear = 2026; // FY 2026-27 (Section 123 applies from Apr 1, 2026)
  final _salaryCtrl = TextEditingController(text: '900000');
  final _otherIncCtrl = TextEditingController(text: '35000');
  final _sec123Ctrl = TextEditingController(text: '150000');
  final _sec80dCtrl = TextEditingController(text: '25000');
  final _hraCtrl = TextEditingController(text: '0');
  final _tdsCtrl = TextEditingController(text: '18000');
  final _aisCtrl = TextEditingController(text: '935000');
  final _form26asCtrl = TextEditingController(text: '18000');
  bool _hasCapGainsOrBiz = false;
  String? _importedTaxDocBanner;

  Future<void> _importTaxDocFile() async {
    final res = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['json', 'csv', 'txt', 'pdf'],
    );
    if (res == null || res.files.single.path == null) return;
    final file = res.files.single;
    final bytes = await File(file.path!).readAsBytes();
    final parsed = AccountantEngine.parseTaxDocumentBytes(bytes, file.name);
    setState(() {
      if (parsed.salaryIncome != null) {
        _salaryCtrl.text = parsed.salaryIncome!.toStringAsFixed(0);
      }
      if (parsed.otherIncome != null) {
        _otherIncCtrl.text = parsed.otherIncome!.toStringAsFixed(0);
      }
      if (parsed.tdsDeducted != null) {
        _tdsCtrl.text = parsed.tdsDeducted!.toStringAsFixed(0);
      }
      if (parsed.sec123Or80c != null) {
        _sec123Ctrl.text = parsed.sec123Or80c!.toStringAsFixed(0);
      }
      if (parsed.sec80d != null) {
        _sec80dCtrl.text = parsed.sec80d!.toStringAsFixed(0);
      }
      if (parsed.aisReportedIncome != null) {
        _aisCtrl.text = parsed.aisReportedIncome!.toStringAsFixed(0);
      }
      if (parsed.form26asTds != null) {
        _form26asCtrl.text = parsed.form26asTds!.toStringAsFixed(0);
      }
      _importedTaxDocBanner = parsed.note;
    });
  }

  @override
  void dispose() {
    _salaryCtrl.dispose();
    _otherIncCtrl.dispose();
    _sec123Ctrl.dispose();
    _sec80dCtrl.dispose();
    _hraCtrl.dispose();
    _tdsCtrl.dispose();
    _aisCtrl.dispose();
    _form26asCtrl.dispose();
    super.dispose();
  }

  Future<void> _addWealthDialog() async {
    final titleCtrl = TextEditingController();
    final invCtrl = TextEditingController();
    final valCtrl = TextEditingController();
    String kind = 'Mutual Fund';

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('Add Wealth / Investment'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: kind,
                  items: ['FD', 'RD', 'PPF', 'EPF', 'Mutual Fund', 'Stocks', 'Gold']
                      .map((k) => DropdownMenuItem(value: k, child: Text(k)))
                      .toList(),
                  onChanged: (v) => setD(() => kind = v ?? kind),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(labelText: 'Title (e.g. Nifty 50 SIP)'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: invCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Invested Amount (₹)'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: valCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Current Value (₹)'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
          ],
        ),
      ),
    );

    if (ok == true && titleCtrl.text.trim().isNotEmpty) {
      final inv = double.tryParse(invCtrl.text) ?? 0;
      final val = double.tryParse(valCtrl.text) ?? inv;
      await ref.read(financeProvider.notifier).saveWealth(
            WealthItem(
              id: 'wlth_${_uuid.v4()}',
              title: titleCtrl.text.trim(),
              kind: kind,
              investedAmount: inv,
              currentValue: val,
              startDate: DateTime.now().subtract(const Duration(days: 365)),
            ),
          );
    }
  }

  Future<void> _addDebtDialog() async {
    final titleCtrl = TextEditingController();
    final balCtrl = TextEditingController();
    final aprCtrl = TextEditingController(text: '18');
    final minCtrl = TextEditingController(text: '2500');

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Loan / Credit Card Debt'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Name')),
              const SizedBox(height: 8),
              TextField(controller: balCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Balance (₹)')),
              const SizedBox(height: 8),
              TextField(controller: aprCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Annual Interest % (APR)')),
              const SizedBox(height: 8),
              TextField(controller: minCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Min Monthly Payment (₹)')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
        ],
      ),
    );

    if (ok == true && titleCtrl.text.trim().isNotEmpty) {
      await ref.read(financeProvider.notifier).saveDebt(
            DebtItem(
              id: 'debt_${_uuid.v4()}',
              title: titleCtrl.text.trim(),
              balance: double.tryParse(balCtrl.text) ?? 0,
              aprPercent: double.tryParse(aprCtrl.text) ?? 12,
              minMonthlyPayment: double.tryParse(minCtrl.text) ?? 1500,
            ),
          );
    }
  }

  Future<void> _addInvoiceDialog() async {
    final clientCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final amtCtrl = TextEditingController();
    final gstCtrl = TextEditingController(text: '18');
    final tdsCtrl = TextEditingController(text: '10');

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Create GST / TDS Invoice'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: clientCtrl, decoration: const InputDecoration(labelText: 'Client Name')),
              const SizedBox(height: 8),
              TextField(controller: phoneCtrl, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Client WhatsApp Phone (optional)')),
              const SizedBox(height: 8),
              TextField(controller: amtCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Subtotal (₹)')),
              const SizedBox(height: 8),
              TextField(controller: gstCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'GST %')),
              const SizedBox(height: 8),
              TextField(controller: tdsCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'TDS % (194J/194C)')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Create')),
        ],
      ),
    );

    if (ok == true && clientCtrl.text.trim().isNotEmpty) {
      final now = DateTime.now();
      await ref.read(financeProvider.notifier).saveInvoice(
            InvoiceItem(
              id: 'inv_${_uuid.v4()}',
              invoiceNumber: 'INV-${now.year}${now.month.toString().padLeft(2, '0')}-${now.millisecond}',
              clientName: clientCtrl.text.trim(),
              clientPhone: phoneCtrl.text.trim(),
              subtotal: double.tryParse(amtCtrl.text) ?? 0,
              gstPercent: double.tryParse(gstCtrl.text) ?? 18,
              tdsPercent: double.tryParse(tdsCtrl.text) ?? 0,
              dueDate: now.add(const Duration(days: 15)),
              createdAt: now,
            ),
          );
    }
  }

  Future<void> _addAssetDialog() async {
    final nameCtrl = TextEditingController();
    final costCtrl = TextEditingController();
    final depCtrl = TextEditingController(text: '40');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Business Asset'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Asset Name (e.g. MacBook)')),
            const SizedBox(height: 8),
            TextField(controller: costCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Purchase Cost (₹)')),
            const SizedBox(height: 8),
            TextField(controller: depCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Annual Depreciation %')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
        ],
      ),
    );
    if (ok == true && nameCtrl.text.trim().isNotEmpty) {
      await ref.read(financeProvider.notifier).saveAsset(
            AssetItem(
              id: 'ast_${_uuid.v4()}',
              name: nameCtrl.text.trim(),
              category: 'Equipment',
              purchaseCost: double.tryParse(costCtrl.text) ?? 0,
              depreciationRatePercent: double.tryParse(depCtrl.text) ?? 40,
              purchaseDate: DateTime.now().subtract(const Duration(days: 370)),
            ),
          );
    }
  }

  @override
  Widget build(BuildContext context) {
    final finance = ref.watch(financeProvider);
    final settings = ref.watch(settingsProvider);
    final fColors = Theme.of(context).extension<FinanceColors>()!;

    final totalInvested = finance.wealthItems.fold<double>(0, (s, w) => s + w.investedAmount);
    final totalCurrent = finance.wealthItems.fold<double>(0, (s, w) => s + w.currentValue);
    final cashflows = <({DateTime date, double amount})>[
      for (final w in finance.wealthItems) (date: w.startDate, amount: -w.investedAmount),
      if (totalCurrent > 0) (date: DateTime.now(), amount: totalCurrent),
    ];
    final xirr = AccountantEngine.calculateXirr(cashflows);

    final debtPlans = AccountantEngine.compareDebtStrategies(
      debts: finance.debtItems,
      extraMonthlyPayment: _extraDebtPayment,
    );

    final taxResult = AccountantEngine.compareTaxRegimes(
      fyStartYear: _fyStartYear,
      salaryIncome: double.tryParse(_salaryCtrl.text) ?? 0,
      bankInterestAndOther: double.tryParse(_otherIncCtrl.text) ?? 0,
      sec80cOr123Deduction: double.tryParse(_sec123Ctrl.text) ?? 0,
      sec80dHealthDeduction: double.tryParse(_sec80dCtrl.text) ?? 0,
      hraOrOtherDeductions: double.tryParse(_hraCtrl.text) ?? 0,
      tdsDeducted: double.tryParse(_tdsCtrl.text) ?? 0,
      aisReportedIncome: double.tryParse(_aisCtrl.text) ?? 0,
      form26asTds: double.tryParse(_form26asCtrl.text) ?? 0,
      hasCapitalGainsOrBusiness: _hasCapGainsOrBiz,
    );

    final form26asVal = double.tryParse(_form26asCtrl.text) ?? 0;
    final businessSummary = AccountantEngine.analyzeBusinessBooks(
      transactions: finance.transactions,
      invoices: finance.invoices,
      assets: finance.assets,
      rules: finance.recurringRules,
      form26asTds: form26asVal,
    );
    final advanceTaxPlan = AccountantEngine.calculateAdvanceTax(
      estimatedAnnualTax:
          taxResult.recommendedRegime == 'New Regime' ? taxResult.newRegimeTax : taxResult.oldRegimeTax,
      tdsDeducted: (double.tryParse(_tdsCtrl.text) ?? 0) + businessSummary.totalBookTds,
      fyStartYear: _fyStartYear,
    );

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const MunimBrandTitle(title: 'Wealth, Debt & Tax'),
          bottom: TabBar(
            key: TourKeys.wealthTabs,
            tabs: const [
              Tab(text: 'Wealth & Debt'),
              Tab(text: 'ITR & Tax Prep'),
              Tab(text: 'Pro Business'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            // TAB 1: Wealth (FD/PPF/MF/Stocks + XIRR) & Debt Payoff Planner
            ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('Wealth Portfolio (FD, PPF, MF, Stocks)',
                                style: Theme.of(context).textTheme.titleMedium),
                            IconButton(
                              onPressed: _addWealthDialog,
                              icon: const Icon(Icons.add_circle_outline, color: AppColors.primary),
                            ),
                          ],
                        ),
                        Text(
                          'Invested: ${Formatters.currency(totalInvested)} • Value: ${Formatters.currency(totalCurrent)}'
                          '${xirr != null ? ' • XIRR: ${xirr.toStringAsFixed(1)}%' : ''}',
                          style: TextStyle(fontSize: 13, color: fColors.muted),
                        ),
                        const SizedBox(height: 8),
                        for (final w in finance.wealthItems)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text('${w.title} (${w.kind})'),
                            subtitle: Text('Invested ${Formatters.currency(w.investedAmount)}'),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  '${Formatters.currency(w.currentValue)} (${w.gainPercent >= 0 ? '+' : ''}${w.gainPercent.toStringAsFixed(1)}%)',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: w.gain >= 0 ? fColors.income : fColors.expense,
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.delete_outline, size: 18),
                                  onPressed: () =>
                                      ref.read(financeProvider.notifier).deleteWealth(w.id),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('Debt Payoff Planner',
                                style: Theme.of(context).textTheme.titleMedium),
                            IconButton(
                              onPressed: _addDebtDialog,
                              icon: const Icon(Icons.add_circle_outline, color: AppColors.secondary),
                            ),
                          ],
                        ),
                        if (finance.debtItems.isEmpty)
                          Text('Add a credit card or loan to compare Avalanche vs Snowball payoff.',
                              style: TextStyle(color: fColors.muted))
                        else ...[
                          Text('Extra Monthly Payment: ${Formatters.currency(_extraDebtPayment)}'),
                          Slider(
                            min: 0,
                            max: 25000,
                            divisions: 25,
                            value: _extraDebtPayment,
                            onChanged: (v) => setState(() => _extraDebtPayment = v),
                          ),
                          for (final d in finance.debtItems)
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(d.title),
                              subtitle: Text(
                                  '${Formatters.currency(d.balance)} @ ${d.aprPercent.toStringAsFixed(1)}% APR'),
                              trailing: IconButton(
                                icon: const Icon(Icons.delete_outline, size: 18),
                                onPressed: () =>
                                    ref.read(financeProvider.notifier).deleteDebt(d.id),
                              ),
                            ),
                          const Divider(),
                          for (final p in debtPlans)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Text(
                                '• ${p.strategy}: ${p.monthsToFree} months • Interest: ${Formatters.currency(p.totalInterestPaid)}',
                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                              ),
                            ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),

            // TAB 2: ITR Preparation & Tax Regime Comparator (Stage 1 on-phone)
            ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'On-Device Tax Preparation (No portal passwords ever asked)',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.primary),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 38)),
                              onPressed: _importTaxDocFile,
                              icon: const Icon(Icons.upload_file_outlined, size: 17),
                              label: const Text('Import Form 16 / AIS / 26AS'),
                            ),
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 38)),
                              onPressed: () {
                                final interestFromLedger = finance.transactions
                                    .where((t) =>
                                        t.type == TransactionType.income &&
                                        (t.categoryId == 'cat_invest' ||
                                            t.note.toLowerCase().contains('interest') ||
                                            t.merchant.toLowerCase().contains('interest')))
                                    .fold<double>(0, (s, t) => s + t.amount);
                                setState(() {
                                  if (interestFromLedger > 0) {
                                    _otherIncCtrl.text = interestFromLedger.toStringAsFixed(0);
                                  }
                                  _tdsCtrl.text =
                                      businessSummary.totalBookTds.toStringAsFixed(0);
                                  _importedTaxDocBanner =
                                      'Auto-filled ledger bank interest & TDS locally.';
                                });
                              },
                              icon: const Icon(Icons.sync_alt, size: 17),
                              label: const Text('Sync Ledger Interest & TDS'),
                            ),
                          ],
                        ),
                        if (_importedTaxDocBanner != null) ...[
                          const SizedBox(height: 6),
                          Text(
                            '✓ $_importedTaxDocBanner',
                            style: TextStyle(fontSize: 11, color: fColors.income, fontWeight: FontWeight.w600),
                          ),
                        ],
                        const SizedBox(height: 10),
                        SegmentedButton<int>(
                          segments: const [
                            ButtonSegment(value: 2025, label: Text('FY 2025-26 (80C)')),
                            ButtonSegment(value: 2026, label: Text('FY 2026-27 (Sec 123)')),
                          ],
                          selected: {_fyStartYear},
                          onSelectionChanged: (s) => setState(() => _fyStartYear = s.first),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _salaryCtrl,
                          keyboardType: TextInputType.number,
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(labelText: 'Form 16 Gross Salary (₹)'),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _otherIncCtrl,
                          keyboardType: TextInputType.number,
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(labelText: 'Bank Interest & Other Income (₹)'),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _sec123Ctrl,
                          keyboardType: TextInputType.number,
                          onChanged: (_) => setState(() {}),
                          decoration: InputDecoration(labelText: taxResult.section80cLabel),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _sec80dCtrl,
                                keyboardType: TextInputType.number,
                                onChanged: (_) => setState(() {}),
                                decoration: const InputDecoration(labelText: 'Health Insurance 80D (₹)'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextField(
                                controller: _tdsCtrl,
                                keyboardType: TextInputType.number,
                                onChanged: (_) => setState(() {}),
                                decoration: const InputDecoration(labelText: 'TDS Deducted (₹)'),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _aisCtrl,
                                keyboardType: TextInputType.number,
                                onChanged: (_) => setState(() {}),
                                decoration: const InputDecoration(labelText: 'AIS Reported Income (₹)'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextField(
                                controller: _form26asCtrl,
                                keyboardType: TextInputType.number,
                                onChanged: (_) => setState(() {}),
                                decoration: const InputDecoration(labelText: 'Form 26AS TDS (₹)'),
                              ),
                            ),
                          ],
                        ),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Includes Capital Gains or Business Audit'),
                          value: _hasCapGainsOrBiz,
                          onChanged: (v) => setState(() => _hasCapGainsOrBiz = v),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Recommended: ${taxResult.recommendedRegime} (Saves ${Formatters.currency(taxResult.savings)})',
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.primary),
                        ),
                        const SizedBox(height: 8),
                        Text('• New Regime Tax: ${Formatters.currency(taxResult.newRegimeTax)}'),
                        Text('• Old Regime Tax: ${Formatters.currency(taxResult.oldRegimeTax)}'),
                        Text('• Suggested Form: ${taxResult.suggestedItrForm}'),
                        for (final f in taxResult.mismatchFlags) ...[
                          const SizedBox(height: 6),
                          Text('⚠️ $f', style: TextStyle(color: fColors.warning, fontSize: 12)),
                        ],
                        const SizedBox(height: 12),
                        ElevatedButton.icon(
                          onPressed: () {
                            final summary = 'MunimAI Tax Summary (FY ${taxResult.assessmentStartYear}-${(taxResult.assessmentStartYear + 1) % 100})\n'
                                'Gross Income: ${Formatters.currency(taxResult.grossIncome)}\n'
                                'Recommended: ${taxResult.recommendedRegime}\n'
                                'New Regime Tax: ${Formatters.currency(taxResult.newRegimeTax)}\n'
                                'Old Regime Tax: ${Formatters.currency(taxResult.oldRegimeTax)}\n'
                                'Suggested Form: ${taxResult.suggestedItrForm}\n'
                                'Flags: ${taxResult.mismatchFlags.isEmpty ? "None" : taxResult.mismatchFlags.join("; ")}';
                            Share.share(summary, subject: 'MunimAI ITR Preparation Pack');
                          },
                          icon: const Icon(Icons.ios_share),
                          label: const Text('Export Summary for Portal / CA'),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),

            // TAB 3: Pro Professional (Invoices, GST/TDS, Advance Tax, P&L, Assets)
            ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (!settings.isProProfessional)
                  Container(
                    margin: const EdgeInsets.only(bottom: 14),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      gradient: AppColors.aiGradient,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Pro Professional Pack (₹149/mo)',
                          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Invoicing + reminders, TDS & GST tracking, Advance Tax schedule, P&L vs Presumptive 44ADA, and CA Year-End Pack.',
                          style: TextStyle(color: Colors.white70, fontSize: 12),
                        ),
                        const SizedBox(height: 10),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: AppColors.secondary,
                          ),
                          onPressed: () => ref
                              .read(settingsProvider.notifier)
                              .setTier(SubscriptionTier.proProfessional),
                          child: const Text('Activate Pro Professional Demo'),
                        ),
                      ],
                    ),
                  ),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text('Business P&L & Presumptive (44AD / 44ADA)',
                                  style: Theme.of(context).textTheme.titleMedium),
                            ),
                            FilledButton.icon(
                              onPressed: () => ExportReportService.generateAndShareCaYearEndPack(
                                business: businessSummary,
                                taxResult: taxResult,
                                advanceTax: advanceTaxPlan,
                                invoices: finance.invoices,
                                assets: finance.assets,
                              ),
                              icon: const Icon(Icons.picture_as_pdf_outlined, size: 17),
                              label: const Text('CA Year-End Pack'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text('• Business Revenue / Paid Invoices: ${Formatters.currency(businessSummary.businessIncome)}'),
                        Text('• Business Expenses: ${Formatters.currency(businessSummary.businessExpense)} (Claimable: ${Formatters.currency(businessSummary.claimableExpenseTotal)})'),
                        Text('• Annual Depreciation: ${Formatters.currency(businessSummary.annualDepreciation)} (WDV: ${Formatters.currency(businessSummary.totalAssetWdv)})'),
                        Text('• Actual Net Profit: ${Formatters.currency(businessSummary.actualNetProfit)}', style: const TextStyle(fontWeight: FontWeight.w700)),
                        Text('• Sec 44ADA (50% Presumptive): ${Formatters.currency(businessSummary.presumptive44AdaProfit)}'),
                        Text('• Sec 44AD (6% Digital / 8% Cash): ${Formatters.currency(businessSummary.presumptive44Ad6PctProfit)} / ${Formatters.currency(businessSummary.presumptive44Ad8PctProfit)}'),
                        const SizedBox(height: 6),
                        Text(businessSummary.bestBookHint,
                            style: TextStyle(fontSize: 12, color: fColors.income, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 8),
                        Text(
                          '30-Day Business Cash Flow Forecast: ${Formatters.currency(businessSummary.businessForecast30dNet)} (${businessSummary.businessCashflowNote})',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('GST Summary (GSTR-1 / 3B) & Limit Alert',
                            style: Theme.of(context).textTheme.titleMedium),
                        const SizedBox(height: 6),
                        LinearProgressIndicator(
                          value: (businessSummary.annualizedTurnover /
                                  businessSummary.gstLimitThreshold)
                              .clamp(0.0, 1.0),
                          minHeight: 7,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Turnover: ${Formatters.currency(businessSummary.annualizedTurnover)} / ${Formatters.currency(businessSummary.gstLimitThreshold)} threshold',
                          style: const TextStyle(fontSize: 12),
                        ),
                        if (businessSummary.gstLimitAlert != null) ...[
                          const SizedBox(height: 4),
                          Text('⚠️ ${businessSummary.gstLimitAlert}',
                              style: TextStyle(color: fColors.warning, fontSize: 12, fontWeight: FontWeight.w600)),
                        ],
                        const SizedBox(height: 6),
                        Text('• GSTR-1 Outward GST Billed: ${Formatters.currency(businessSummary.gstOutputCollected)}'),
                        Text('• GSTR-3B Claimable Input Credit (ITC): ${Formatters.currency(businessSummary.gstInputCredit)}'),
                        Text('• Net GST Payable Estimate: ${Formatters.currency(businessSummary.gstNetPayable)}',
                            style: const TextStyle(fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('TDS Tracker (Form 26AS) & Advance Tax',
                                style: Theme.of(context).textTheme.titleMedium),
                            IconButton(
                              tooltip: 'Schedule Advance Tax Reminder',
                              onPressed: () async {
                                await NotificationService.instance.showAdminNotification(
                                  id: 901,
                                  title: 'MunimAI Advance Tax Reminder',
                                  body: advanceTaxPlan.nextDueReminder,
                                );
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text(advanceTaxPlan.nextDueReminder)),
                                  );
                                }
                              },
                              icon: const Icon(Icons.notifications_active_outlined, color: AppColors.secondary),
                            ),
                          ],
                        ),
                        Text('• Book TDS (Invoices + TDS tag): ${Formatters.currency(businessSummary.totalBookTds)}'),
                        Text(
                          '• Form 26AS Match: ${Formatters.currency(businessSummary.form26asTds)} (${businessSummary.tdsMatched ? "MATCHED" : "Variance ${Formatters.currency(businessSummary.tdsVariance)}"})',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: businessSummary.tdsMatched ? fColors.income : fColors.warning,
                          ),
                        ),
                        const Divider(),
                        Text('• Net Advance Tax Payable (Sec 208): ${Formatters.currency(advanceTaxPlan.netTaxPayable)}'),
                        Text(advanceTaxPlan.nextDueReminder,
                            style: const TextStyle(fontSize: 12, color: AppColors.primary, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 4),
                        for (final q in advanceTaxPlan.installments)
                          Text(
                            '  ${q.label} (${q.cumulativePercent}%): ${Formatters.currency(q.installmentDue)} (${q.isPast ? "Due passed" : "Upcoming"})',
                            style: const TextStyle(fontSize: 12),
                          ),
                        if (businessSummary.missingReceiptExpenses.isNotEmpty) ...[
                          const Divider(),
                          Text(
                            '⚠️ ${businessSummary.missingReceiptExpenses.length} business expenses >= ₹500 need receipt photos attached to substantiate claims.',
                            style: TextStyle(fontSize: 12, color: fColors.warning),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('Invoices, Status & WhatsApp Reminders',
                                style: Theme.of(context).textTheme.titleMedium),
                            IconButton(
                              onPressed: _addInvoiceDialog,
                              icon: const Icon(Icons.add_circle_outline, color: AppColors.primary),
                            ),
                          ],
                        ),
                        for (final inv in finance.invoices)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text('${inv.invoiceNumber} · ${inv.clientName}'),
                            subtitle: Text(
                              'Net: ${Formatters.currency(inv.netReceivable)} (GST ${inv.gstPercent}% / TDS ${inv.tdsPercent}%) · Due ${Formatters.shortDate(inv.dueDate)}',
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                ActionChip(
                                  label: Text(
                                    inv.status.toUpperCase(),
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      color: inv.status == 'paid'
                                          ? fColors.income
                                          : (inv.status == 'overdue' ? fColors.expense : fColors.warning),
                                    ),
                                  ),
                                  onPressed: () {
                                    final next = inv.status == 'unpaid'
                                        ? 'paid'
                                        : (inv.status == 'paid' ? 'overdue' : 'unpaid');
                                    ref
                                        .read(financeProvider.notifier)
                                        .updateInvoiceStatus(inv, next);
                                  },
                                ),
                                IconButton(
                                  tooltip: 'Send WhatsApp / Share Reminder',
                                  icon: const Icon(Icons.send_outlined, color: AppColors.primary),
                                  onPressed: () {
                                    final msg =
                                        'Hi ${inv.clientName}, gentle payment reminder for ${inv.invoiceNumber} (${Formatters.currency(inv.netReceivable)} due ${Formatters.shortDate(inv.dueDate)}). Thank you!';
                                    final phone = inv.clientPhone.replaceAll(RegExp(r'[^0-9]'), '');
                                    final waLink = phone.isNotEmpty
                                        ? '\nWhatsApp: https://wa.me/$phone?text=${Uri.encodeComponent(msg)}'
                                        : '';
                                    Share.share('$msg$waLink');
                                  },
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('Asset Register & Depreciation',
                                style: Theme.of(context).textTheme.titleMedium),
                            IconButton(
                              onPressed: _addAssetDialog,
                              icon: const Icon(Icons.add_circle_outline, color: AppColors.secondary),
                            ),
                          ],
                        ),
                        for (final a in finance.assets)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(a.name),
                            subtitle: Text(
                              'Cost: ${Formatters.currency(a.purchaseCost)} • Dep: ${a.depreciationRatePercent}%',
                            ),
                            trailing: Text(
                              'WDV ${Formatters.currency(a.currentBookValue(DateTime.now()))}',
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
