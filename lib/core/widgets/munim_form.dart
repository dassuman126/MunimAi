import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import 'munim_logo.dart';

/// Shared bottom sheet wrapper for MunimAI forms.
/// Supports unsaved-changes confirmation and a sticky bottom [saveBar].
class MunimFormSheet extends StatelessWidget {
  const MunimFormSheet({
    super.key,
    required this.title,
    this.subtitle,
    this.headerAction,
    this.hasUnsavedChanges = false,
    required this.body,
    required this.saveBar,
  });

  final String title;
  final String? subtitle;
  final Widget? headerAction;
  final bool hasUnsavedChanges;
  final Widget body;
  final Widget saveBar;

  Future<bool> _confirmDiscard(BuildContext context) async {
    if (!hasUnsavedChanges) return true;
    final discard = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Discard unsaved entry?'),
        content: const Text('You have entered details that have not been saved yet.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep Editing'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.expense),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    return discard ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return PopScope(
      canPop: !hasUnsavedChanges,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _confirmDiscard(context) && context.mounted) {
          Navigator.pop(context);
        }
      },
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.only(bottom: bottomInset),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.92,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 12, 8),
                  child: Row(
                    children: [
                      const MunimLogo(size: 28),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleLarge
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                            if (subtitle != null)
                              Text(
                                subtitle!,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                          ],
                        ),
                      ),
                      ?headerAction,
                      IconButton(
                        tooltip: 'Close',
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () async {
                          if (await _confirmDiscard(context) && context.mounted) {
                            Navigator.pop(context);
                          }
                        },
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
                    child: body,
                  ),
                ),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
                  child: saveBar,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Big rupee amount field with quick additive chips and inline validation.
class AmountField extends StatelessWidget {
  const AmountField({
    super.key,
    required this.controller,
    this.errorText,
    this.autofocus = false,
    this.quickAmounts = const [100, 200, 500, 1000],
    this.onChanged,
  });

  final TextEditingController controller;
  final String? errorText;
  final bool autofocus;
  final List<int> quickAmounts;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: controller,
          autofocus: autofocus,
          onChanged: onChanged,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800),
          decoration: InputDecoration(
            prefixText: '₹ ',
            hintText: '0',
            errorText: errorText,
          ),
        ),
        if (quickAmounts.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: quickAmounts.map((v) {
              return ActionChip(
                label: Text('+₹$v', style: const TextStyle(fontWeight: FontWeight.w600)),
                onPressed: () {
                  HapticFeedback.selectionClick();
                  final curr = double.tryParse(controller.text.replaceAll(',', '').trim()) ?? 0;
                  final next = (curr + v).toStringAsFixed(0);
                  controller.text = next;
                  controller.selection = TextSelection.fromPosition(
                    TextPosition(offset: next.length),
                  );
                  onChanged?.call(next);
                },
              );
            }).toList(),
          ),
        ],
      ],
    );
  }
}

/// Reusable horizontal or wrapped chip selector.
class ChipSelector<T> extends StatelessWidget {
  const ChipSelector({
    super.key,
    required this.items,
    required this.selected,
    required this.labelOf,
    required this.onSelected,
    this.iconOf,
    this.colorOf,
    this.scrollable = false,
  });

  final List<T> items;
  final T? selected;
  final String Function(T) labelOf;
  final IconData? Function(T)? iconOf;
  final Color? Function(T)? colorOf;
  final ValueChanged<T> onSelected;
  final bool scrollable;

  @override
  Widget build(BuildContext context) {
    final chips = items.map((item) {
      final isSel = item == selected;
      final icon = iconOf?.call(item);
      final color = colorOf?.call(item);
      return ChoiceChip(
        selected: isSel,
        avatar: icon != null ? Icon(icon, size: 17, color: color) : null,
        label: Text(labelOf(item)),
        onSelected: (_) {
          HapticFeedback.selectionClick();
          onSelected(item);
        },
      );
    }).toList();

    if (scrollable) {
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (var i = 0; i < chips.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              chips[i],
            ],
          ],
        ),
      );
    }

    return Wrap(spacing: 8, runSpacing: 8, children: chips);
  }
}

/// Today / Yesterday / Pick Date chip row.
class DateChips extends StatelessWidget {
  const DateChips({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final DateTime value;
  final ValueChanged<DateTime> onChanged;

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final isToday = _sameDay(value, today);
    final isYesterday = _sameDay(value, yesterday);

    return Wrap(
      spacing: 8,
      children: [
        ChoiceChip(
          label: const Text('Today'),
          selected: isToday,
          onSelected: (_) => onChanged(DateTime(now.year, now.month, now.day, now.hour, now.minute)),
        ),
        ChoiceChip(
          label: const Text('Yesterday'),
          selected: isYesterday,
          onSelected: (_) => onChanged(yesterday),
        ),
        ActionChip(
          avatar: const Icon(Icons.calendar_today_outlined, size: 16),
          label: Text(!isToday && !isYesterday ? Formatters.shortDate(value) : 'Pick date'),
          onPressed: () async {
            final picked = await showDatePicker(
              context: context,
              initialDate: value,
              firstDate: DateTime(2020),
              lastDate: DateTime(2030),
            );
            if (picked != null) onChanged(picked);
          },
        ),
      ],
    );
  }
}

/// Sticky bottom save bar with light haptic feedback.
class SaveBar extends StatelessWidget {
  const SaveBar({
    super.key,
    required this.label,
    required this.onSave,
    this.secondaryLabel,
    this.onSecondary,
    this.isSaving = false,
  });

  final String label;
  final VoidCallback onSave;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;
  final bool isSaving;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        if (secondaryLabel != null && onSecondary != null) ...[
          Expanded(
            child: OutlinedButton(
              onPressed: isSaving
                  ? null
                  : () {
                      HapticFeedback.lightImpact();
                      onSecondary!();
                    },
              child: Text(secondaryLabel!, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          ),
          const SizedBox(width: 10),
        ],
        Expanded(
          flex: 2,
          child: ElevatedButton.icon(
            onPressed: isSaving
                ? null
                : () {
                    HapticFeedback.lightImpact();
                    onSave();
                  },
            icon: isSaving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : const Icon(Icons.check_rounded),
            label: Text(label),
          ),
        ),
      ],
    );
  }
}
