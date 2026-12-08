import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:uuid/uuid.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/munim_form.dart';
import '../../data/services/bill_ocr_service.dart';
import '../../data/services/smart_parser_service.dart';
import '../../domain/models/finance_models.dart';
import '../../providers/finance_provider.dart';
import '../../providers/settings_provider.dart';

Future<bool?> showAddTransactionSheet(
  BuildContext context, {
  TransactionItem? existing,
  String source = 'user',
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => AddTransactionSheet(existing: existing, source: source),
  );
}

enum _EntryKind { expense, income, transfer }

class AddTransactionSheet extends ConsumerStatefulWidget {
  final TransactionItem? existing;
  final String source;
  const AddTransactionSheet({super.key, this.existing, this.source = 'user'});

  @override
  ConsumerState<AddTransactionSheet> createState() => _AddTransactionSheetState();
}

class _AddTransactionSheetState extends ConsumerState<AddTransactionSheet> {
  final _amountCtrl = TextEditingController();
  final _merchantCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  final _smartCtrl = TextEditingController();
  final _speech = SpeechToText();
  final _uuid = const Uuid();

  late _EntryKind _kind;
  late String _categoryId;
  late String _accountId;
  String? _transferAccountId;
  late PaymentMode _paymentMode;
  late DateTime _date;
  late RecurringInterval _recurring;
  String? _receiptPath;
  bool _showSmartBar = false;
  bool _showMore = false;
  bool _isListeningNote = false;
  bool _isSaving = false;
  String? _amountError;
  String? _smartSuggestionLabel;
  String _ledgerScope = 'personal';
  String _taxTag = '';

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    final finance = ref.read(financeProvider);
    if (e?.isTransfer == true) {
      _kind = _EntryKind.transfer;
    } else if (e?.type == TransactionType.income) {
      _kind = _EntryKind.income;
    } else {
      _kind = _EntryKind.expense;
    }

    final txType = _kind == _EntryKind.income
        ? TransactionType.income
        : TransactionType.expense;
    _categoryId = e?.categoryId ??
        (finance.categories.where((c) => c.type == txType).firstOrNull?.id ??
            'cat_food');
    _accountId = e?.accountId ??
        (finance.accounts.firstOrNull?.id ?? 'acc_upi');
    _transferAccountId = e?.transferAccountId ??
        finance.accounts.where((a) => a.id != _accountId).firstOrNull?.id;
    _paymentMode = e?.paymentMode ?? PaymentMode.upi;
    _date = e?.date ?? DateTime.now();
    _recurring = e?.recurringInterval ?? RecurringInterval.none;
    _receiptPath = e?.receiptPath;
    final currentScope = ref.read(settingsProvider).activeLedgerScope;
    _ledgerScope = e?.ledgerScope ??
        (currentScope == 'all' ? 'personal' : currentScope);
    _taxTag = e?.taxTag ?? '';
    _showMore = e != null &&
        (_recurring != RecurringInterval.none ||
            _taxTag.isNotEmpty ||
            _receiptPath != null);

    if (e != null) {
      _amountCtrl.text = e.amount.toStringAsFixed(0);
      _merchantCtrl.text = e.merchant;
      _noteCtrl.text = e.note;
    }
  }

  @override
  void dispose() {
    _speech.stop();
    _amountCtrl.dispose();
    _merchantCtrl.dispose();
    _noteCtrl.dispose();
    _smartCtrl.dispose();
    super.dispose();
  }

  bool get _hasUnsavedChanges {
    if (widget.existing != null) return false;
    return _amountCtrl.text.trim().isNotEmpty ||
        _merchantCtrl.text.trim().isNotEmpty ||
        _noteCtrl.text.trim().isNotEmpty;
  }

  void _onMerchantChanged(String val) {
    final trimmed = val.trim();
    if (trimmed.length < 2 || _kind == _EntryKind.transfer) {
      if (_smartSuggestionLabel != null) {
        setState(() => _smartSuggestionLabel = null);
      }
      return;
    }
    final finance = ref.read(financeProvider);
    final draft = SmartParserService.parse(
      trimmed,
      learnedRules: finance.learnedCategoryRules,
    );
    final cat = finance.categoryMap[draft.categoryId];
    if (cat != null &&
        cat.id != 'cat_other' &&
        cat.type == (_kind == _EntryKind.income ? TransactionType.income : TransactionType.expense)) {
      setState(() {
        _categoryId = cat.id;
        _smartSuggestionLabel = '$trimmed → ${cat.name}';
      });
    } else if (_smartSuggestionLabel != null) {
      setState(() => _smartSuggestionLabel = null);
    }
  }

  void _applySmartParse() {
    final text = _smartCtrl.text.trim();
    if (text.isEmpty) return;
    final draft = SmartParserService.parse(
      text,
      learnedRules: ref.read(financeProvider).learnedCategoryRules,
    );
    setState(() {
      _kind = draft.type == TransactionType.income
          ? _EntryKind.income
          : _EntryKind.expense;
      _categoryId = draft.categoryId;
      _paymentMode = draft.paymentMode;
      _accountId =
          ref.read(financeProvider.notifier).findAccountIdForMode(draft.paymentMode);
      if (draft.amount != null) {
        _amountCtrl.text = draft.amount!.toStringAsFixed(
          draft.amount! % 1 == 0 ? 0 : 2,
        );
        _amountError = null;
      }
      _merchantCtrl.text = draft.merchant;
      _noteCtrl.text = draft.note;
      _showSmartBar = false;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Auto-filled details! Review and tap Save.')),
    );
  }

  Future<void> _toggleMicNote() async {
    if (_isListeningNote) {
      await _speech.stop();
      setState(() => _isListeningNote = false);
      return;
    }
    if (Platform.isAndroid) {
      const channel = MethodChannel('com.munimai.app/sms');
      final ok = await channel.invokeMethod<bool>('requestMicPermission') ?? false;
      if (!ok) return;
    }
    final ready = await _speech.initialize();
    if (!ready) return;
    setState(() => _isListeningNote = true);
    await _speech.listen(
      listenOptions: SpeechListenOptions(
        localeId: 'en_IN',
        listenFor: const Duration(seconds: 15),
        pauseFor: const Duration(seconds: 2),
      ),
      onResult: (res) {
        if (!mounted) return;
        setState(() => _noteCtrl.text = res.recognizedWords);
        if (res.finalResult) setState(() => _isListeningNote = false);
      },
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
        _kind = d.type == TransactionType.income
            ? _EntryKind.income
            : _EntryKind.expense;
        _categoryId = d.categoryId;
        _paymentMode = d.paymentMode;
        if (d.amount != null && d.amount! > 0) {
          _amountCtrl.text = d.amount!.toStringAsFixed(d.amount! % 1 == 0 ? 0 : 2);
          _amountError = null;
        }
        _merchantCtrl.text = d.merchant;
        _noteCtrl.text = d.note;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            d.amount != null
                ? 'Scanned bill! Extracted ₹${d.amount!.toStringAsFixed(0)} at ${d.merchant}.'
                : 'Bill attached. Please verify amount.',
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
    final txType = _kind == _EntryKind.income
        ? TransactionType.income
        : TransactionType.expense;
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
    final name = nameCtrl.text.trim();
    nameCtrl.dispose();

    if (created == true && name.isNotEmpty) {
      final cat = CategoryItem(
        id: 'cat_${_uuid.v4()}',
        name: name,
        type: txType,
        iconCodePoint: AppIcons.other,
        colorValue: chosenColor,
        isCustom: true,
      );
      await ref.read(financeProvider.notifier).saveCategory(cat);
      if (mounted) setState(() => _categoryId = cat.id);
    }
  }

  Future<void> _save({bool addAnother = false}) async {
    final amount = double.tryParse(_amountCtrl.text.replaceAll(',', '').trim());
    if (amount == null || amount <= 0) {
      setState(() => _amountError = 'Enter an amount greater than ₹0');
      return;
    }
    setState(() {
      _amountError = null;
      _isSaving = true;
    });

    final txType = _kind == _EntryKind.income
        ? TransactionType.income
        : TransactionType.expense;
    final isTransfer = _kind == _EntryKind.transfer;
    final finance = ref.read(financeProvider);
    final safeAccountId = finance.accounts.any((a) => a.id == _accountId)
        ? _accountId
        : (finance.accounts.firstOrNull?.id ?? 'acc_upi');
    final safeTransferId = isTransfer &&
            _transferAccountId != null &&
            _transferAccountId != safeAccountId &&
            finance.accounts.any((a) => a.id == _transferAccountId)
        ? _transferAccountId
        : null;

    final item = TransactionItem(
      id: widget.existing?.id ?? 'tx_${_uuid.v4()}',
      amount: amount,
      type: txType,
      categoryId: isTransfer ? 'cat_other' : _categoryId,
      accountId: safeAccountId,
      note: _noteCtrl.text.trim(),
      merchant: _merchantCtrl.text.trim().isNotEmpty
          ? _merchantCtrl.text.trim()
          : (isTransfer ? 'Self Transfer' : ''),
      date: _date,
      paymentMode: _paymentMode,
      recurringInterval: _recurring,
      receiptPath: _receiptPath,
      createdAt: widget.existing?.createdAt ?? DateTime.now(),
      isTransfer: isTransfer,
      transferAccountId: safeTransferId,
      isBusiness: _ledgerScope == 'business',
      taxTag: _taxTag,
      ledgerScope: _ledgerScope,
      source: widget.existing?.source ?? widget.source,
    );

    await ref.read(financeProvider.notifier).addOrUpdateTransaction(item);
    if (!mounted) return;

    if (addAnother) {
      setState(() {
        _isSaving = false;
        _amountCtrl.clear();
        _merchantCtrl.clear();
        _noteCtrl.clear();
        _smartSuggestionLabel = null;
        _receiptPath = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Saved ₹${amount.toStringAsFixed(0)}. Ready for next entry!'),
        ),
      );
    } else {
      Navigator.pop(context, true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final finance = ref.watch(financeProvider);
    final strings = ref.watch(stringsProvider);
    final txType = _kind == _EntryKind.income
        ? TransactionType.income
        : TransactionType.expense;
    final cats = finance.categories.where((c) => c.type == txType).toList();
    if (cats.isNotEmpty && !cats.any((c) => c.id == _categoryId)) {
      _categoryId = cats.first.id;
    }

    final accounts = finance.accounts;
    final selectedAcc = accounts.where((a) => a.id == _accountId).firstOrNull ??
        accounts.firstOrNull;
    final transferDestAccounts =
        accounts.where((a) => a.id != selectedAcc?.id).toList();
    final selectedDestAcc = transferDestAccounts
            .where((a) => a.id == _transferAccountId)
            .firstOrNull ??
        transferDestAccounts.firstOrNull;

    return MunimFormSheet(
      title: widget.existing == null ? strings.addTransaction : 'Edit Transaction',
      subtitle: widget.source == 'tour' ? 'Practice Tour Entry' : null,
      hasUnsavedChanges: _hasUnsavedChanges,
      headerAction: TextButton.icon(
        onPressed: () => setState(() => _showSmartBar = !_showSmartBar),
        icon: const Icon(Icons.auto_awesome, size: 17),
        label: const Text('Smart Fill'),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_showSmartBar) ...[
            Container(
              padding: const EdgeInsets.all(12),
              margin: const EdgeInsets.only(bottom: 12),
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
                      hintText: 'Paste SMS or type: "Rs.450 at Swiggy via UPI"',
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
                        child: const Text('Sample'),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          minimumSize: const Size(110, 40),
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

          // 1. Type switch: Expense / Income / Transfer
          SegmentedButton<_EntryKind>(
            segments: [
              ButtonSegment(
                value: _EntryKind.expense,
                label: Text(strings.expense),
                icon: const Icon(Icons.arrow_upward_rounded, size: 17),
              ),
              ButtonSegment(
                value: _EntryKind.income,
                label: Text(strings.income),
                icon: const Icon(Icons.arrow_downward_rounded, size: 17),
              ),
              const ButtonSegment(
                value: _EntryKind.transfer,
                label: Text('Transfer'),
                icon: Icon(Icons.swap_horiz_rounded, size: 17),
              ),
            ],
            selected: {_kind},
            onSelectionChanged: (sel) => setState(() => _kind = sel.first),
          ),
          const SizedBox(height: 14),

          // 2. Big Amount Field + Quick Chips
          AmountField(
            controller: _amountCtrl,
            errorText: _amountError,
            autofocus: widget.existing == null,
            onChanged: (_) {
              if (_amountError != null) setState(() => _amountError = null);
            },
          ),
          const SizedBox(height: 14),

          // 3. Merchant / Payee + Smart Suggestion
          TextField(
            controller: _merchantCtrl,
            onChanged: _onMerchantChanged,
            decoration: InputDecoration(
              labelText: _kind == _EntryKind.transfer
                  ? 'Transfer Label (optional)'
                  : 'Merchant / Payee',
              hintText: _kind == _EntryKind.transfer
                  ? 'e.g. Credit Card Bill, Self Transfer'
                  : 'e.g. Swiggy, Rent, Salary',
              prefixIcon: const Icon(Icons.storefront_outlined),
            ),
          ),
          if (_smartSuggestionLabel != null) ...[
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.auto_awesome, size: 14, color: AppColors.primary),
                  const SizedBox(width: 6),
                  Text(
                    'Smart match: $_smartSuggestionLabel',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),

          // 4. Category Chips (hidden for transfers)
          if (_kind != _EntryKind.transfer) ...[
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
            ChipSelector<CategoryItem>(
              items: cats,
              selected: cats.where((c) => c.id == _categoryId).firstOrNull,
              labelOf: (c) => c.name,
              iconOf: (c) => c.icon,
              colorOf: (c) => c.color,
              onSelected: (c) => setState(() => _categoryId = c.id),
            ),
            const SizedBox(height: 14),
          ],

          // 5. Account Chips with live balances
          Text(
            _kind == _EntryKind.transfer ? 'From Account' : 'Account',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 6),
          ChipSelector<AccountItem>(
            items: accounts,
            selected: selectedAcc,
            scrollable: true,
            labelOf: (a) => '${a.name} (${Formatters.compactCurrency(finance.accountBalance(a))})',
            colorOf: (a) => Color(a.colorValue),
            onSelected: (a) => setState(() {
              _accountId = a.id;
              _paymentMode = _modeForAccountKind(a.kind);
              if (_transferAccountId == a.id) {
                _transferAccountId =
                    accounts.where((x) => x.id != a.id).firstOrNull?.id;
              }
            }),
          ),
          if (_kind == _EntryKind.transfer && transferDestAccounts.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text('To Account', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 6),
            ChipSelector<AccountItem>(
              items: transferDestAccounts,
              selected: selectedDestAcc,
              scrollable: true,
              labelOf: (a) => '${a.name} (${Formatters.compactCurrency(finance.accountBalance(a))})',
              onSelected: (a) => setState(() => _transferAccountId = a.id),
            ),
          ],
          const SizedBox(height: 14),

          // 6. Date Chips
          Text('Date', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 6),
          DateChips(
            value: _date,
            onChanged: (d) => setState(() => _date = d),
          ),
          const SizedBox(height: 14),

          // 7. Note field with mic button
          TextField(
            controller: _noteCtrl,
            decoration: InputDecoration(
              labelText: 'Note (optional)',
              hintText: _isListeningNote ? 'Listening...' : 'Add a note or tap mic',
              suffixIcon: IconButton(
                tooltip: 'Voice Note',
                icon: Icon(
                  _isListeningNote ? Icons.stop_circle : Icons.mic_none_rounded,
                  color: _isListeningNote ? AppColors.expense : AppColors.secondary,
                ),
                onPressed: _toggleMicNote,
              ),
            ),
          ),
          const SizedBox(height: 10),

          // 8. "More" collapsed section (Payment Mode, Repeat, Space/Tax, Receipt/OCR)
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            initiallyExpanded: _showMore,
            onExpansionChanged: (v) => setState(() => _showMore = v),
            title: const Text(
              'More options (Repeat, Space, Tax, Bill Scan)',
              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
            ),
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Payment Mode', style: TextStyle(fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    ChipSelector<PaymentMode>(
                      items: PaymentMode.values,
                      selected: _paymentMode,
                      labelOf: (m) => m.name.toUpperCase(),
                      onSelected: (m) => setState(() => _paymentMode = m),
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<RecurringInterval>(
                      initialValue: _recurring,
                      decoration: const InputDecoration(labelText: 'Repeat'),
                      items: RecurringInterval.values
                          .map((r) => DropdownMenuItem(
                                value: r,
                                child: Text(
                                  r == RecurringInterval.none
                                      ? 'One-time'
                                      : r.name.toUpperCase(),
                                ),
                              ))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _recurring = v);
                      },
                    ),
                    const SizedBox(height: 10),
                    const Text('Space & Tax Tag', style: TextStyle(fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    ChipSelector<String>(
                      items: const ['personal', 'family', 'business'],
                      selected: _ledgerScope,
                      labelOf: (s) => s.toUpperCase(),
                      onSelected: (s) => setState(() => _ledgerScope = s),
                    ),
                    const SizedBox(height: 6),
                    ChipSelector<String>(
                      items: const ['', '123_80C', '80D', 'HRA', 'GST_INPUT', 'TDS'],
                      selected: _taxTag,
                      labelOf: (t) => t.isEmpty ? 'No Tax Tag' : t,
                      onSelected: (t) => setState(() => _taxTag = t),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            minimumSize: const Size(0, 42),
                            backgroundColor: AppColors.secondary,
                          ),
                          onPressed: () => _scanBillPro(ImageSource.camera),
                          icon: const Icon(Icons.document_scanner_outlined, size: 18),
                          label: const Text('Pro: Scan Bill'),
                        ),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(minimumSize: const Size(0, 42)),
                          onPressed: () => _pickReceipt(ImageSource.gallery),
                          icon: const Icon(Icons.attach_file, size: 18),
                          label: const Text('Attach Photo'),
                        ),
                        if (_receiptPath != null)
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.file(
                              File(_receiptPath!),
                              width: 42,
                              height: 42,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => const Icon(Icons.receipt_long),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      saveBar: SaveBar(
        label: strings.save,
        secondaryLabel: widget.existing == null ? 'Save & +1' : null,
        onSecondary: widget.existing == null ? () => _save(addAnother: true) : null,
        isSaving: _isSaving,
        onSave: () => _save(),
      ),
    );
  }

  PaymentMode _modeForAccountKind(String kind) {
    final k = kind.toLowerCase();
    if (k.contains('bank')) return PaymentMode.bank;
    if (k.contains('cash')) return PaymentMode.cash;
    if (k.contains('card')) return PaymentMode.card;
    return PaymentMode.upi;
  }
}
