import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/services/sms_import_service.dart';
import '../../domain/models/finance_models.dart';
import '../../providers/finance_provider.dart';
import '../../providers/settings_provider.dart';

Future<void> showSmsImportSheet(BuildContext context) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => const SmsImportSheet(),
  );
}

class SmsImportSheet extends ConsumerStatefulWidget {
  const SmsImportSheet({super.key});

  @override
  ConsumerState<SmsImportSheet> createState() => _SmsImportSheetState();
}

class _SmsImportSheetState extends ConsumerState<SmsImportSheet> {
  final _smsCtrl = TextEditingController();
  List<ParsedSmsItem> _items = [];
  final _uuid = const Uuid();

  @override
  void dispose() {
    _smsCtrl.dispose();
    super.dispose();
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (data?.text != null && data!.text!.trim().isNotEmpty) {
      _smsCtrl.text = data.text!.trim();
      _parseText();
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Clipboard is empty. Copy bank/UPI SMS text first.')),
      );
    }
  }

  void _parseText() {
    final list = SmsImportService.instance.parseBatchSmsText(_smsCtrl.text);
    setState(() => _items = list);
    if (list.isEmpty && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No financial debit/credit SMS amounts detected.')),
      );
    }
  }

  Future<void> _importSelected() async {
    final selected = _items.where((i) => i.selected).toList();
    if (selected.isEmpty) return;

    final financeNotifier = ref.read(financeProvider.notifier);
    final txns = selected.map((item) {
      final d = item.draft;
      final accId = financeNotifier.findAccountIdForMode(d.paymentMode);
      return TransactionItem(
        id: 'tx_sms_${item.id}_${_uuid.v4().substring(0, 6)}',
        amount: d.amount ?? 0,
        type: d.type,
        categoryId: d.categoryId,
        accountId: accId,
        note: 'SMS: ${item.body}',
        merchant: d.merchant,
        date: item.date,
        paymentMode: d.paymentMode,
        createdAt: DateTime.now(),
      );
    }).toList();

    final count = await financeNotifier.addTransactionsBulk(txns);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Imported $count transactions from SMS!')),
      );
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final fColors = Theme.of(context).extension<FinanceColors>()!;

    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.82,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          16,
          20,
          MediaQuery.of(context).viewInsets.bottom + 20,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.sms_outlined, color: AppColors.secondary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Pro: Bank & UPI SMS Batch Import',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (!settings.isPro) ...[
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: AppColors.aiGradient,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Pro Feature Required',
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Upgrade to MunimAI Pro to batch-parse copied bank/UPI alert SMSes locally on your device.',
                      style: TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: AppColors.secondary,
                      ),
                      onPressed: () => ref
                          .read(settingsProvider.notifier)
                          .setTier(SubscriptionTier.proHosted),
                      child: const Text('Activate Pro Demo'),
                    ),
                  ],
                ),
              ),
            ] else ...[
              Text(
                'Paste one or more bank/UPI SMS alerts (1 per line) or tap Paste Clipboard. Parsed 100% locally.',
                style: TextStyle(fontSize: 12, color: fColors.muted),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _smsCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  hintText:
                      'Rs.450 debited at Swiggy via UPI\nINR 72,000 credited to SBI A/c Salary',
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pasteFromClipboard,
                      icon: const Icon(Icons.content_paste_go_outlined, size: 18),
                      label: const Text('Paste Clipboard'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _parseText,
                      icon: const Icon(Icons.auto_awesome, size: 18),
                      label: const Text('Parse SMS'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Expanded(
                child: _items.isEmpty
                    ? Center(
                        child: Text(
                          'Paste bank/UPI SMS messages above to preview and import.',
                          style: TextStyle(color: fColors.muted),
                          textAlign: TextAlign.center,
                        ),
                      )
                    : ListView.builder(
                        itemCount: _items.length,
                        itemBuilder: (ctx, i) {
                          final item = _items[i];
                          final isInc = item.draft.type == TransactionType.income;
                          return CheckboxListTile(
                            value: item.selected,
                            onChanged: (v) => setState(() => item.selected = v ?? false),
                            title: Text(item.draft.merchant, style: const TextStyle(fontWeight: FontWeight.w600)),
                            subtitle: Text(
                              item.body,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 11),
                            ),
                            secondary: Text(
                              '${isInc ? '+' : '-'}${Formatters.currency(item.draft.amount ?? 0)}',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: isInc ? fColors.income : fColors.expense,
                              ),
                            ),
                          );
                        },
                      ),
              ),
              if (_items.isNotEmpty)
                ElevatedButton(
                  onPressed: _importSelected,
                  child: Text(
                    'Import ${_items.where((e) => e.selected).length} SMS Transactions',
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
