import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../core/theme/app_theme.dart';
import '../../core/tour/tour_controller.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/munim_logo.dart';
import '../../data/services/bank_statement_import_service.dart';
import '../../domain/models/finance_models.dart';
import '../../providers/finance_provider.dart';
import '../../providers/settings_provider.dart';

class BankStatementImportScreen extends ConsumerStatefulWidget {
  const BankStatementImportScreen({super.key});

  @override
  ConsumerState<BankStatementImportScreen> createState() =>
      _BankStatementImportScreenState();
}

class _BankStatementImportScreenState
    extends ConsumerState<BankStatementImportScreen> {
  String _selectedBankCode = 'AUTO';
  String? _selectedAccountId;
  BankStatementImportResult? _result;
  bool _isParsing = false;
  bool _isImporting = false;
  final _uuid = const Uuid();

  Future<void> _pickFile() async {
    setState(() => _isParsing = true);
    try {
      final finance = ref.read(financeProvider);
      final isPro = ref.read(settingsProvider).isPro;
      final res = await BankStatementImportService.instance.pickAndParse(
        bankCode: _selectedBankCode,
        learnedRules: finance.learnedCategoryRules,
        existingTransactions: finance.transactions,
        allowPdf: isPro,
      );
      if (mounted) {
        setState(() {
          _result = res;
          _isParsing = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isParsing = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    }
  }

  Future<void> _importSelected() async {
    final res = _result;
    if (res == null) return;
    final finance = ref.read(financeProvider);
    final targetAcc = _selectedAccountId ??
        finance.accounts
            .where((a) => a.kind.toLowerCase().contains('bank'))
            .firstOrNull
            ?.id ??
        finance.accounts.first.id;

    final selectedRows = res.rows.where((r) => r.selected).toList();
    if (selectedRows.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select at least one row to import.')),
      );
      return;
    }

    setState(() => _isImporting = true);
    final now = DateTime.now();
    final txns = selectedRows
        .map(
          (r) => TransactionItem(
            id: 'tx_stmt_${_uuid.v4()}',
            amount: r.amount,
            type: r.type,
            categoryId: r.categoryId,
            accountId: targetAcc,
            note: '${res.detectedBank}: ${r.narration}',
            merchant: r.merchant,
            date: r.date,
            paymentMode: r.paymentMode,
            isTransfer: r.isTransfer,
            createdAt: now,
          ),
        )
        .toList();

    final count =
        await ref.read(financeProvider.notifier).addTransactionsBulk(txns);
    if (mounted) {
      setState(() => _isImporting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Imported $count transactions from ${res.detectedBank}!')),
      );
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final finance = ref.watch(financeProvider);
    final fColors = Theme.of(context).extension<FinanceColors>()!;
    final bankAccounts = finance.accounts;
    final activeAccountId = _selectedAccountId ??
        bankAccounts
            .where((a) => a.kind.toLowerCase().contains('bank'))
            .firstOrNull
            ?.id ??
        bankAccounts.firstOrNull?.id;

    return Scaffold(
      appBar: AppBar(title: const MunimBrandTitle(title: 'Import Bank Statement')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Supports Excel (.xlsx) & CSV statements from all 12 Indian Nationalized Banks (SBI, PNB, BoB, Canara, Union, BoI, Indian Bank, CBI, IOB, UCO, BoM, PSB) + Private Banks.',
                      style: TextStyle(fontSize: 12),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: _selectedBankCode,
                      decoration: const InputDecoration(labelText: 'Bank Format'),
                      items: BankStatementImportService.supportedBanks
                          .map((b) => DropdownMenuItem(
                                value: b.code,
                                child: Text(
                                  b.isNationalized && b.code != 'AUTO'
                                      ? '${b.name} (PSU)'
                                      : b.name,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _selectedBankCode = v);
                      },
                    ),
                    const SizedBox(height: 10),
                    if (activeAccountId != null)
                      DropdownButtonFormField<String>(
                        initialValue: activeAccountId,
                        decoration: const InputDecoration(labelText: 'Target Ledger Account'),
                        items: bankAccounts
                            .map((a) => DropdownMenuItem(
                                  value: a.id,
                                  child: Text('${a.name} (${a.kind})'),
                                ))
                            .toList(),
                        onChanged: (v) => setState(() => _selectedAccountId = v),
                      ),
                    const SizedBox(height: 12),
                    ElevatedButton.icon(
                      key: TourKeys.bankImportBtn,
                      onPressed: _isParsing ? null : _pickFile,
                      icon: const Icon(Icons.upload_file_outlined),
                      label: Text(_isParsing
                          ? 'Parsing Statement...'
                          : (ref.watch(settingsProvider).isPro
                              ? 'Choose Bank Excel, CSV or PDF (Pro)'
                              : 'Choose Bank Excel (.xlsx) or CSV')),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (_result != null) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      '${_result!.detectedBank} • ${_result!.rows.length} rows found',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      final allSelected = _result!.rows.every((r) => r.selected);
                      setState(() {
                        for (final r in _result!.rows) {
                          r.selected = !allSelected;
                        }
                      });
                    },
                    child: const Text('Toggle All'),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 90),
                itemCount: _result!.rows.length,
                itemBuilder: (context, i) {
                  final r = _result!.rows[i];
                  final isInc = r.type == TransactionType.income;
                  return CheckboxListTile(
                    value: r.selected,
                    onChanged: (v) => setState(() => r.selected = v ?? false),
                    title: Text(
                      r.merchant,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      '${Formatters.shortDate(r.date)} • ${r.paymentMode.name.toUpperCase()}'
                      '${r.isDuplicateInLedger ? ' • DUPLICATE SKIPPED' : ''}'
                      '${r.isTransfer ? ' • TRANSFER' : ''}'
                      ' • ${r.narration}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    secondary: Text(
                      '${isInc ? '+' : '-'}${Formatters.currency(r.amount)}',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: isInc ? fColors.income : fColors.expense,
                      ),
                    ),
                  );
                },
              ),
            ),
          ] else
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    'Pick a bank statement exported as .xlsx or .csv to preview and import expenses & income automatically.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: fColors.muted),
                  ),
                ),
              ),
            ),
        ],
      ),
      bottomNavigationBar: _result == null || _result!.rows.isEmpty
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: ElevatedButton(
                  onPressed: _isImporting ? null : _importSelected,
                  child: Text(
                    _isImporting
                        ? 'Importing...'
                        : 'Import ${_result!.rows.where((r) => r.selected).length} Transactions',
                  ),
                ),
              ),
            ),
    );
  }
}
