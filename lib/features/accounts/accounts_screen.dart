import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../core/theme/app_theme.dart';
import '../../core/tour/tour_controller.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/munim_logo.dart';
import '../../domain/models/finance_models.dart';
import '../../providers/finance_provider.dart';

class AccountsScreen extends ConsumerWidget {
  const AccountsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final finance = ref.watch(financeProvider);
    final fColors = Theme.of(context).extension<FinanceColors>()!;

    return Scaffold(
      appBar: AppBar(
        title: const MunimBrandTitle(title: 'Accounts & Balances'),
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: TourKeys.accountsAddBtn,
        onPressed: () => showAccountEditorSheet(context),
        icon: const Icon(Icons.add),
        label: const Text('Add Account'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Total Net Balance', style: Theme.of(context).textTheme.bodySmall),
                  const SizedBox(height: 4),
                  Text(
                    Formatters.currency(finance.netWorth),
                    style: Theme.of(context).textTheme.displaySmall,
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: ['Bank', 'UPI', 'Cash', 'Credit Card'].map((kind) {
                      final total = finance.accounts
                          .where((a) => _matchesKind(a.kind, kind))
                          .fold<double>(0, (s, a) => s + finance.accountBalance(a));
                      return Chip(
                        label: Text('$kind: ${Formatters.compactCurrency(total)}'),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          ...finance.accounts.map((acc) {
            final balance = finance.accountBalance(acc);
            final isCard = acc.isCreditCard;
            final usedCard = isCard && balance < 0 ? balance.abs() : 0.0;
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Card(
                child: ListTile(
                  onTap: () => showAccountEditorSheet(context, existing: acc),
                  leading: CircleAvatar(
                    backgroundColor: Color(acc.colorValue).withValues(alpha: 0.16),
                    child: Icon(
                      _iconForKind(acc.kind),
                      color: Color(acc.colorValue),
                    ),
                  ),
                  title: Row(
                    children: [
                      Expanded(
                        child: Text(
                          acc.name,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: Color(acc.colorValue).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          acc.kind,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: Color(acc.colorValue),
                          ),
                        ),
                      ),
                    ],
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (acc.accountDetails.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            acc.accountDetails,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                      if (isCard && acc.creditLimit > 0) ...[
                        const SizedBox(height: 6),
                        LinearProgressIndicator(
                          value: (usedCard / acc.creditLimit).clamp(0.0, 1.0),
                          borderRadius: BorderRadius.circular(4),
                          color: usedCard > acc.creditLimit * 0.7
                              ? fColors.expense
                              : AppColors.secondary,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Limit: ${Formatters.currency(acc.creditLimit)} • Available: ${Formatters.currency((acc.creditLimit - usedCard).clamp(0, acc.creditLimit))}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ],
                  ),
                  trailing: Text(
                    Formatters.currency(balance),
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                      color: balance < 0 ? fColors.expense : fColors.income,
                    ),
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  static bool _matchesKind(String rawKind, String group) {
    final k = rawKind.toLowerCase();
    switch (group) {
      case 'Bank':
        return k.contains('bank');
      case 'UPI':
        return k.contains('upi') || k.contains('wallet');
      case 'Cash':
        return k.contains('cash');
      case 'Credit Card':
        return k.contains('card');
      default:
        return false;
    }
  }

  static IconData _iconForKind(String kind) {
    final k = kind.toLowerCase();
    if (k.contains('bank')) return Icons.account_balance;
    if (k.contains('upi') || k.contains('wallet')) return Icons.qr_code_2;
    if (k.contains('card')) return Icons.credit_card;
    return Icons.payments_outlined;
  }
}

Future<void> showAccountEditorSheet(
  BuildContext context, {
  AccountItem? existing,
}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _AccountEditorSheet(existing: existing),
  );
}

class _AccountEditorSheet extends ConsumerStatefulWidget {
  final AccountItem? existing;
  const _AccountEditorSheet({this.existing});

  @override
  ConsumerState<_AccountEditorSheet> createState() => _AccountEditorSheetState();
}

class _AccountEditorSheetState extends ConsumerState<_AccountEditorSheet> {
  final _nameCtrl = TextEditingController();
  final _balanceCtrl = TextEditingController();
  final _limitCtrl = TextEditingController();
  final _detailsCtrl = TextEditingController();
  final _uuid = const Uuid();

  late String _kind;
  late int _colorValue;

  static const _kinds = ['Bank', 'UPI', 'Cash', 'Credit Card'];

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _kind = e == null
        ? 'Bank'
        : (e.kind == 'Wallet'
            ? 'UPI'
            : (e.kind == 'Card' ? 'Credit Card' : e.kind));
    if (!_kinds.contains(_kind)) _kind = 'Bank';
    _colorValue = e?.colorValue ?? AppColors.chart.first.toARGB32();
    if (e != null) {
      _nameCtrl.text = e.name;
      _balanceCtrl.text = e.initialBalance.toStringAsFixed(0);
      _limitCtrl.text = e.creditLimit > 0 ? e.creditLimit.toStringAsFixed(0) : '';
      _detailsCtrl.text = e.accountDetails;
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _balanceCtrl.dispose();
    _limitCtrl.dispose();
    _detailsCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter an account name')),
      );
      return;
    }
    final bal = double.tryParse(_balanceCtrl.text.replaceAll(',', '').trim()) ?? 0;
    final limit = double.tryParse(_limitCtrl.text.replaceAll(',', '').trim()) ?? 0;

    final item = AccountItem(
      id: widget.existing?.id ?? 'acc_${_uuid.v4()}',
      name: name,
      kind: _kind,
      initialBalance: bal,
      colorValue: _colorValue,
      iconName: _kind.toLowerCase(),
      creditLimit: _kind == 'Credit Card' ? limit : 0,
      accountDetails: _detailsCtrl.text.trim(),
    );

    await ref.read(financeProvider.notifier).saveAccount(item);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  widget.existing == null ? 'Add Account / Wallet' : 'Edit Account',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
                ),
                if (widget.existing != null)
                  IconButton(
                    icon: const Icon(Icons.delete_outline, color: AppColors.expense),
                    onPressed: () async {
                      await ref
                          .read(financeProvider.notifier)
                          .deleteAccount(widget.existing!.id);
                      if (context.mounted) Navigator.pop(context);
                    },
                  ),
              ],
            ),
            const SizedBox(height: 12),
            const Text('Account Type', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: _kinds.map((k) {
                return ChoiceChip(
                  label: Text(k),
                  selected: _kind == k,
                  onSelected: (_) => setState(() => _kind = k),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _nameCtrl,
              decoration: InputDecoration(
                labelText: 'Account Name',
                hintText: switch (_kind) {
                  'Bank' => 'e.g. SBI Savings, PNB Salary',
                  'UPI' => 'e.g. GPay / PhonePe UPI',
                  'Cash' => 'e.g. Wallet Cash, Home Safe',
                  _ => 'e.g. HDFC Millennia Card',
                },
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _balanceCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
              decoration: InputDecoration(
                labelText: _kind == 'Credit Card'
                    ? 'Opening Balance / Outstanding (use - for due)'
                    : 'Opening / Current Amount (₹)',
                prefixText: '₹ ',
              ),
            ),
            if (_kind == 'Credit Card') ...[
              const SizedBox(height: 10),
              TextField(
                controller: _limitCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Credit Card Limit (₹)',
                  prefixText: '₹ ',
                  hintText: 'e.g. 150000',
                ),
              ),
            ],
            const SizedBox(height: 10),
            TextField(
              controller: _detailsCtrl,
              decoration: InputDecoration(
                labelText: 'Bank / UPI ID / Last 4 Digits (Optional)',
                hintText: switch (_kind) {
                  'Bank' => 'e.g. SBI A/c ••4321',
                  'UPI' => 'e.g. name@oksbi',
                  'Cash' => 'e.g. Physical cash reserve',
                  _ => 'e.g. Visa ••8812',
                },
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: AppColors.chart.map((col) {
                final sel = col.toARGB32() == _colorValue;
                return InkWell(
                  onTap: () => setState(() => _colorValue = col.toARGB32()),
                  child: CircleAvatar(
                    radius: 14,
                    backgroundColor: col,
                    child: sel ? const Icon(Icons.check, size: 15, color: Colors.white) : null,
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 18),
            ElevatedButton(
              onPressed: _save,
              child: const Text('Save Account'),
            ),
          ],
        ),
      ),
    );
  }
}
