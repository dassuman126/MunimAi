import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/services/bill_ocr_service.dart';
import '../../data/services/smart_parser_service.dart';
import '../../domain/models/finance_models.dart';
import '../../providers/finance_provider.dart';
import '../../providers/settings_provider.dart';

Future<void> showAddTransactionSheet(
  BuildContext context, {
  TransactionItem? existing,
}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => AddTransactionSheet(existing: existing),
  );
}

class AddTransactionSheet extends ConsumerStatefulWidget {
  final TransactionItem? existing;
  const AddTransactionSheet({super.key, this.existing});

  @override
  ConsumerState<AddTransactionSheet> createState() => _AddTransactionSheetState();
}

class _AddTransactionSheetState extends ConsumerState<AddTransactionSheet> {
  final _amountCtrl = TextEditingController();
  final _merchantCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  final _smartCtrl = TextEditingController();
  final _uuid = const Uuid();

  late TransactionType _type;
  late String _categoryId;
  late String _accountId;
  late PaymentMode _paymentMode;
  late DateTime _date;
  late RecurringInterval _recurring;
  String? _receiptPath;
  bool _showSmartBar = false;
  bool _isTransfer = false;
  String _ledgerScope = 'personal';
  String _taxTag = '';

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    final finance = ref.read(financeProvider);
    _type = e?.type ?? TransactionType.expense;
    _categoryId = e?.categoryId ??
        (finance.categories
                .where((c) => c.type == _type)
                .firstOrNull
                ?.id ??
            'cat_food');
    _accountId = e?.accountId ??
        (finance.accounts.firstOrNull?.id ?? 'acc_upi');
    _paymentMode = e?.paymentMode ?? PaymentMode.upi;
    _date = e?.date ?? DateTime.now();
    _recurring = e?.recurringInterval ?? RecurringInterval.none;
    _receiptPath = e?.receiptPath;
    _isTransfer = e?.isTransfer ?? false;
    final currentScope = ref.read(settingsProvider).activeLedgerScope;
    _ledgerScope = e?.ledgerScope ??
        (currentScope == 'all' ? 'personal' : currentScope);
    _taxTag = e?.taxTag ?? '';
    if (e != null) {
      _amountCtrl.text = e.amount.toStringAsFixed(0);
      _merchantCtrl.text = e.merchant;
      _noteCtrl.text = e.note;
    }
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _merchantCtrl.dispose();
    _noteCtrl.dispose();
    _smartCtrl.dispose();
    super.dispose();
  }

  void _applySmartParse() {
    final text = _smartCtrl.text.trim();
    if (text.isEmpty) return;
    final draft = SmartParserService.parse(
      text,
      learnedRules: ref.read(financeProvider).learnedCategoryRules,
    );
    setState(() {
      _type = draft.type;
      _categoryId = draft.categoryId;
      _paymentMode = draft.paymentMode;
      if (draft.amount != null) {
        _amountCtrl.text = draft.amount!.toStringAsFixed(
          draft.amount! % 1 == 0 ? 0 : 2,
        );
      }
      _merchantCtrl.text = draft.merchant;
      _noteCtrl.text = draft.note;
      _showSmartBar = false;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Smart parsed details! Review and tap Save.')),
    );
  }

  Future<void> _pickReceipt(ImageSource source) async {
    try {
      final picker = ImagePicker();
      final file = await picker.pickImage(source: source, imageQuality: 75);
      if (file != null && mounted) {
        setState(() => _receiptPath = file.path);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Camera/Gallery unavailable on this device.')),
        );
      }
    }
  }

  Future<void> _scanBillPro(ImageSource source) async {
    final settings = ref.read(settingsProvider);
    if (!settings.isPro) {
      final upgrade = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Pro Feature: Bill OCR'),
          content: const Text(
            'Auto-extracting amount, merchant, and category from scanned bills is a MunimAI Pro feature.',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Later')),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Activate Pro Demo'),
            ),
          ],
        ),
      );
      if (upgrade == true) {
        await ref.read(settingsProvider.notifier).setTier(SubscriptionTier.proHosted);
      } else {
        return;
      }
    }

    try {
      final res = await BillOcrService.instance.scanBill(source);
      if (res == null || !mounted) return;
      final d = res.draft;
      setState(() {
        _receiptPath = res.imagePath;
        _type = d.type;
        _categoryId = d.categoryId;
        _paymentMode = d.paymentMode;
        if (d.amount != null && d.amount! > 0) {
          _amountCtrl.text = d.amount!.toStringAsFixed(d.amount! % 1 == 0 ? 0 : 2);
        }
        _merchantCtrl.text = d.merchant;
        _noteCtrl.text = d.note;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            d.amount != null
                ? 'Scanned bill! Extracted ₹${d.amount!.toStringAsFixed(0)} at ${d.merchant}.'
                : 'Bill attached. Could not detect total cleanly — please verify amount.',
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Bill scan failed: $e')),
        );
      }
    }
  }

  Future<void> _createCustomCategoryDialog() async {
    final nameCtrl = TextEditingController();
    int chosenIcon = AppIcons.other;
    int chosenColor = AppColors.chart.first.toARGB32();

    final created = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) => AlertDialog(
          title: const Text('New Category'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(hintText: 'Category name'),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: AppColors.chart.map((col) {
                  final sel = col.toARGB32() == chosenColor;
                  return InkWell(
                    onTap: () => setDialog(() => chosenColor = col.toARGB32()),
                    child: CircleAvatar(
                      radius: 14,
                      backgroundColor: col,
                      child: sel ? const Icon(Icons.check, size: 16, color: Colors.white) : null,
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Create'),
            ),
          ],
        ),
      ),
    );

    if (created == true && nameCtrl.text.trim().isNotEmpty) {
      final cat = CategoryItem(
        id: 'cat_${_uuid.v4()}',
        name: nameCtrl.text.trim(),
        type: _type,
        iconCodePoint: chosenIcon,
        colorValue: chosenColor,
        isCustom: true,
      );
      await ref.read(financeProvider.notifier).saveCategory(cat);
      setState(() => _categoryId = cat.id);
    }
  }

  Future<void> _save() async {
    final amount = double.tryParse(_amountCtrl.text.replaceAll(',', '').trim());
    if (amount == null || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a valid amount')),
      );
      return;
    }

    final item = TransactionItem(
      id: widget.existing?.id ?? 'tx_${_uuid.v4()}',
      amount: amount,
      type: _type,
      categoryId: _categoryId,
      accountId: _accountId,
      note: _noteCtrl.text.trim(),
      merchant: _merchantCtrl.text.trim(),
      date: _date,
      paymentMode: _paymentMode,
      recurringInterval: _recurring,
      receiptPath: _receiptPath,
      createdAt: widget.existing?.createdAt ?? DateTime.now(),
      isTransfer: _isTransfer,
      isBusiness: _ledgerScope == 'business',
      taxTag: _taxTag,
      ledgerScope: _ledgerScope,
    );

    await ref.read(financeProvider.notifier).addOrUpdateTransaction(item);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final finance = ref.watch(financeProvider);
    final strings = ref.watch(stringsProvider);
    final cats = finance.categories.where((c) => c.type == _type).toList();
    if (cats.isNotEmpty && !cats.any((c) => c.id == _categoryId)) {
      _categoryId = cats.first.id;
    }

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 12,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  widget.existing == null ? strings.addTransaction : 'Edit Transaction',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
                ),
                TextButton.icon(
                  onPressed: () => setState(() => _showSmartBar = !_showSmartBar),
                  icon: const Icon(Icons.auto_awesome, size: 18),
                  label: const Text('SMS / Voice Parse'),
                ),
              ],
            ),
            if (_showSmartBar) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.secondary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.secondary.withValues(alpha: 0.3)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: _smartCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        hintText:
                            'Paste bank SMS or type: "Rs.450 debited at Swiggy via UPI"',
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          onPressed: () {
                            _smartCtrl.text =
                                'Rs.540 debited from A/c **4321 at Zomato via UPI';
                          },
                          child: const Text('Try Sample'),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            minimumSize: const Size(120, 40),
                            backgroundColor: AppColors.secondary,
                          ),
                          onPressed: _applySmartParse,
                          child: const Text('Auto-Fill'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            SegmentedButton<TransactionType>(
              segments: [
                ButtonSegment(
                  value: TransactionType.expense,
                  label: Text(strings.expense),
                  icon: const Icon(Icons.arrow_upward_rounded),
                ),
                ButtonSegment(
                  value: TransactionType.income,
                  label: Text(strings.income),
                  icon: const Icon(Icons.arrow_downward_rounded),
                ),
              ],
              selected: {_type},
              onSelectionChanged: (sel) => setState(() => _type = sel.first),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _amountCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
              decoration: const InputDecoration(
                prefixText: '₹ ',
                hintText: '0',
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [100, 500, 1000, 5000].map((v) {
                return ActionChip(
                  label: Text('+₹$v'),
                  onPressed: () {
                    final curr = double.tryParse(_amountCtrl.text) ?? 0;
                    _amountCtrl.text = (curr + v).toStringAsFixed(0);
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Category', style: Theme.of(context).textTheme.titleMedium),
                TextButton.icon(
                  onPressed: _createCustomCategoryDialog,
                  icon: const Icon(Icons.add, size: 16),
                  label: const Text('Custom'),
                ),
              ],
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: cats.map((cat) {
                final selected = cat.id == _categoryId;
                return ChoiceChip(
                  selected: selected,
                  avatar: Icon(cat.icon, size: 18, color: cat.color),
                  label: Text(cat.name),
                  onSelected: (_) => setState(() => _categoryId = cat.id),
                );
              }).toList(),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _merchantCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Merchant / Payee',
                      hintText: 'e.g. Swiggy, Rent',
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _accountId,
                    decoration: const InputDecoration(labelText: 'Account'),
                    items: finance.accounts
                        .map((a) => DropdownMenuItem(value: a.id, child: Text(a.name)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _accountId = v);
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _noteCtrl,
              decoration: const InputDecoration(
                labelText: 'Note (optional)',
                hintText: 'Lunch with team, receipt details...',
              ),
            ),
            const SizedBox(height: 12),
            Text('Payment Mode', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              children: PaymentMode.values.map((m) {
                return ChoiceChip(
                  label: Text(m.name.toUpperCase()),
                  selected: _paymentMode == m,
                  onSelected: (_) => setState(() => _paymentMode = m),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: _date,
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2030),
                      );
                      if (picked != null) setState(() => _date = picked);
                    },
                    icon: const Icon(Icons.calendar_today_outlined, size: 18),
                    label: Text(Formatters.fullDate(_date)),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: DropdownButtonFormField<RecurringInterval>(
                    initialValue: _recurring,
                    decoration: const InputDecoration(labelText: 'Repeat'),
                    items: RecurringInterval.values
                        .map((r) => DropdownMenuItem(
                              value: r,
                              child: Text(r == RecurringInterval.none ? 'One-time' : r.name.toUpperCase()),
                            ))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _recurring = v);
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Self-Transfer / Card Bill Payment'),
              subtitle: const Text('Excludes from monthly expense & income totals'),
              value: _isTransfer,
              onChanged: (v) => setState(() => _isTransfer = v),
            ),
            const Text('Space & Tax Tag', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              children: ['personal', 'family', 'business'].map((scope) {
                return ChoiceChip(
                  label: Text(scope.toUpperCase()),
                  selected: _ledgerScope == scope,
                  onSelected: (_) => setState(() => _ledgerScope = scope),
                );
              }).toList(),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              children: ['', '123_80C', '80D', 'HRA', 'GST_INPUT', 'TDS'].map((tag) {
                return ChoiceChip(
                  label: Text(tag.isEmpty ? 'No Tax Tag' : tag),
                  selected: _taxTag == tag,
                  onSelected: (_) => setState(() => _taxTag = tag),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(0, 44),
                    backgroundColor: AppColors.secondary,
                  ),
                  onPressed: () => _scanBillPro(ImageSource.camera),
                  icon: const Icon(Icons.document_scanner_outlined, size: 18),
                  label: const Text('Pro: Scan Bill (Camera)'),
                ),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
                  onPressed: () => _scanBillPro(ImageSource.gallery),
                  icon: const Icon(Icons.receipt_long_outlined, size: 18),
                  label: const Text('Pro: Bill Gallery'),
                ),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
                  onPressed: () => _pickReceipt(ImageSource.gallery),
                  icon: const Icon(Icons.attach_file, size: 18),
                  label: const Text('Attach Photo'),
                ),
                if (_receiptPath != null)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.file(
                      File(_receiptPath!),
                      width: 44,
                      height: 44,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => const Icon(Icons.receipt_long),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 18),
            ElevatedButton(
              onPressed: _save,
              child: Text(strings.save),
            ),
          ],
        ),
      ),
    );
  }
}
