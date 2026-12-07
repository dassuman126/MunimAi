import '../../domain/models/finance_models.dart';

class ParsedTransactionDraft {
  final double? amount;
  final TransactionType type;
  final String categoryId;
  final PaymentMode paymentMode;
  final String merchant;
  final String note;
  final RecurringInterval recurringInterval;
  final DateTime? date;

  const ParsedTransactionDraft({
    required this.amount,
    required this.type,
    required this.categoryId,
    required this.paymentMode,
    required this.merchant,
    required this.note,
    this.recurringInterval = RecurringInterval.none,
    this.date,
  });
}

enum VoiceCommandIntent {
  addExpense,
  addIncome,
  addSubscription,
  fetchTransactions,
  chat,
}

class ParsedVoiceCommand {
  final VoiceCommandIntent intent;
  final ParsedTransactionDraft? draft;
  final String? queryKeyword;
  final TransactionType? filterType;
  final PaymentMode? filterMode;
  final bool onlySubscriptions;
  final int limit;

  const ParsedVoiceCommand({
    required this.intent,
    this.draft,
    this.queryKeyword,
    this.filterType,
    this.filterMode,
    this.onlySubscriptions = false,
    this.limit = 8,
  });
}

/// Parses bank SMS, UPI alerts, voice transcripts, scanned bills, and natural-language queries.
class SmartParserService {
  static ParsedTransactionDraft parse(
    String input, {
    Map<String, String> learnedRules = const {},
  }) {
    final text = input.trim();
    final lower = text.toLowerCase();

    // Extract amount (supports Rs., INR, ₹, commas)
    final amountRegex = RegExp(
      r'(?:rs\.?|inr|₹)?\s*([0-9]{1,3}(?:,[0-9]{2,3})+|[0-9]+(?:\.[0-9]{1,2})?)',
      caseSensitive: false,
    );
    double? amount;
    for (final match in amountRegex.allMatches(text)) {
      final raw = match.group(1)?.replaceAll(',', '');
      final parsed = double.tryParse(raw ?? '');
      // Avoid picking up 4-digit masked card/account numbers right after ** or XX
      final start = match.start;
      final prefix = start >= 2 ? text.substring(start - 2, start).toLowerCase() : '';
      if (prefix.contains('*') || prefix.contains('x')) continue;
      if (parsed != null && parsed > 0) {
        amount = parsed;
        break;
      }
    }

    // Determine income vs expense (English + Hindi/Hinglish + Bengali)
    final isIncome = lower.contains('credited') ||
        lower.contains('received') ||
        lower.contains('salary') ||
        lower.contains('refund') ||
        lower.contains('cashback') ||
        lower.contains('dividend') ||
        lower.contains('income') ||
        lower.contains('deposited') ||
        lower.contains('earned') ||
        lower.contains('mila') ||
        lower.contains('aaya') ||
        lower.contains('tankha') ||
        lower.contains('vetan') ||
        lower.contains('beton') ||
        lower.contains('peyechi');

    final type = isIncome ? TransactionType.income : TransactionType.expense;

    // Determine payment mode (check explicit UPI before generic A/c mention)
    PaymentMode mode = PaymentMode.upi;
    if (lower.contains('upi') || lower.contains('gpay') || lower.contains('phonepe') || lower.contains('bhim')) {
      mode = PaymentMode.upi;
    } else if (lower.contains('credit card') || lower.contains('debit card') || lower.contains('card') || lower.contains('visa') || lower.contains('mastercard') || lower.contains('rupay')) {
      mode = PaymentMode.card;
    } else if (lower.contains('cash')) {
      mode = PaymentMode.cash;
    } else if (lower.contains('neft') || lower.contains('imps') || lower.contains('rtgs') || lower.contains('netbanking') || lower.contains('bank') || lower.contains('a/c')) {
      mode = PaymentMode.bank;
    } else if (lower.contains('wallet') || lower.contains('paytm')) {
      mode = PaymentMode.wallet;
    }

    // Guess merchant
    String merchant = '';
    final atMatch = RegExp(r'(?:at|to|from|on|for)\s+([A-Za-z0-9 &._-]{2,28})', caseSensitive: false)
        .firstMatch(text);
    if (atMatch != null) {
      merchant = atMatch
          .group(1)!
          .trim()
          .split(RegExp(r'\s+(?:on|via|for|ref|using|by|with|per|monthly|weekly|yearly|every)\b', caseSensitive: false))
          .first
          .trim();
    }

    // Detect recurring interval for subscriptions
    RecurringInterval interval = RecurringInterval.none;
    if (lower.contains('subscription') || lower.contains('subscribe') || lower.contains('recurring') || lower.contains('autopay') || lower.contains('sip')) {
      if (lower.contains('yearly') || lower.contains('annual') || lower.contains('per year')) {
        interval = RecurringInterval.yearly;
      } else if (lower.contains('weekly') || lower.contains('per week')) {
        interval = RecurringInterval.weekly;
      } else if (lower.contains('daily') || lower.contains('every day')) {
        interval = RecurringInterval.daily;
      } else {
        interval = RecurringInterval.monthly;
      }
    }

    var categoryId = guessCategoryId(lower, isIncome);
    final merchantLower = merchant.trim().toLowerCase();
    if (learnedRules.isNotEmpty) {
      if (merchantLower.isNotEmpty && learnedRules.containsKey(merchantLower)) {
        categoryId = learnedRules[merchantLower]!;
      } else {
        for (final entry in learnedRules.entries) {
          if (lower.contains(entry.key)) {
            categoryId = entry.value;
            break;
          }
        }
      }
    }

    return ParsedTransactionDraft(
      amount: amount,
      type: type,
      categoryId: categoryId,
      paymentMode: mode,
      merchant: merchant.isEmpty ? _fallbackMerchant(categoryId) : merchant,
      note: text,
      recurringInterval: interval,
    );
  }

  static String guessCategoryId(String lower, bool isIncome) {
    if (isIncome) {
      if (lower.contains('freelance') || lower.contains('client') || lower.contains('invoice')) {
        return 'cat_freelance';
      } else if (lower.contains('dividend') || lower.contains('interest') || lower.contains('mutual')) {
        return 'cat_invest';
      }
      return 'cat_salary';
    }
    if (_hasAny(lower, ['blinkit', 'zepto', 'bigbasket', 'dmart', 'grocery', 'groceries', 'milk', 'vegetables', 'fruits', 'supermarket', 'sabzi', 'doodh', 'rashan', 'bazaar', 'mudikhana'])) {
      return 'cat_groceries';
    } else if (_hasAny(lower, ['swiggy', 'zomato', 'cafe', 'coffee', 'restaurant', 'dinner', 'lunch', 'breakfast', 'tea', 'pizza', 'burger', 'biryani', 'food', 'dining', 'khana', 'chai', 'nashta', 'khabar'])) {
      return 'cat_food';
    } else if (_hasAny(lower, ['uber', 'ola', 'rapido', 'metro', 'petrol', 'diesel', 'fuel', 'cab', 'auto', 'bus', 'train', 'flight', 'transport', 'kiraya', 'bhada', 'yatra'])) {
      return 'cat_transport';
    } else if (_hasAny(lower, ['rent', 'electricity', 'water', 'wifi', 'broadband', 'jio', 'airtel', 'gas', 'bill', 'recharge', 'bijli', 'makan'])) {
      return 'cat_rent';
    } else if (_hasAny(lower, ['amazon', 'flipkart', 'myntra', 'ajio', 'shoes', 'clothes', 'shopping', 'mall', 'kapda', 'kharidari', 'kenakata'])) {
      return 'cat_shopping';
    } else if (_hasAny(lower, ['pharmacy', 'apollo', 'hospital', 'doctor', 'clinic', 'medicine', 'health', 'gym', 'medical', 'dawai', 'osudh'])) {
      return 'cat_health';
    } else if (_hasAny(lower, ['netflix', 'spotify', 'prime', 'hotstar', 'youtube', 'movie', 'pvr', 'inox', 'game', 'ott'])) {
      return 'cat_ent';
    } else if (_hasAny(lower, ['emi', 'sip', 'loan', 'mutual fund', 'zerodha', 'groww'])) {
      return 'cat_emi';
    } else if (_hasAny(lower, ['course', 'udemy', 'book', 'tuition', 'college', 'school'])) {
      return 'cat_edu';
    }
    return 'cat_other';
  }

  /// Parses voice or chat instructions into actionable ledger commands or transaction fetches.
  static ParsedVoiceCommand parseVoiceOrCommand(String input) {
    final text = input.trim();
    final lower = text.toLowerCase();

    // 1) Fetch / query transactions intent
    final isFetchQuery = _hasAny(lower, [
      'fetch ',
      'show my ',
      'list my ',
      'get my ',
      'find transactions',
      'recent transactions',
      'last transactions',
      'show transactions',
      'fetch transactions',
      'fetch expense',
      'fetch income',
      'fetch subscription',
      'show subscriptions',
      'list subscriptions',
      'how much did i spend on',
      'transactions for ',
    ]);
    if (isFetchQuery) {
      TransactionType? filterType;
      if (lower.contains('income') || lower.contains('salary') || lower.contains('credit')) {
        filterType = TransactionType.income;
      } else if (lower.contains('expense') || lower.contains('spend') || lower.contains('spent') || lower.contains('debit')) {
        filterType = TransactionType.expense;
      }

      PaymentMode? filterMode;
      if (lower.contains('upi')) {
        filterMode = PaymentMode.upi;
      } else if (lower.contains('credit card') || lower.contains('card')) {
        filterMode = PaymentMode.card;
      } else if (lower.contains('cash')) {
        filterMode = PaymentMode.cash;
      } else if (lower.contains('bank')) {
        filterMode = PaymentMode.bank;
      }

      final onlySubs = lower.contains('subscription') || lower.contains('recurring');

      int limit = 8;
      final limitMatch = RegExp(r'\b(?:last|top|recent)\s+(\d{1,2})\b').firstMatch(lower);
      if (limitMatch != null) {
        limit = int.tryParse(limitMatch.group(1)!) ?? 8;
      }

      String? keyword;
      final kwMatch = RegExp(r'(?:on|at|for|from)\s+([a-z0-9 &_-]{2,20})').firstMatch(lower);
      if (kwMatch != null) {
        final candidate = kwMatch.group(1)!.trim();
        if (!['me', 'my', 'transactions', 'expense', 'expenses', 'income'].contains(candidate)) {
          keyword = candidate;
        }
      }

      return ParsedVoiceCommand(
        intent: VoiceCommandIntent.fetchTransactions,
        queryKeyword: keyword,
        filterType: filterType,
        filterMode: filterMode,
        onlySubscriptions: onlySubs,
        limit: limit.clamp(1, 25),
      );
    }

    // 2) Add Subscription / Expense / Income intent
    final draft = parse(text);
    final hasAmount = draft.amount != null && draft.amount! > 0;
    final hasAddVerb = _hasAny(lower, [
      'add ',
      'log ',
      'record ',
      'spent ',
      'paid ',
      'bought ',
      'received ',
      'credited ',
      'debited ',
      'earned ',
      'subscribe',
      'subscription',
      'expense ',
      'income ',
      'kharch',
      'diya',
      'mila',
      'khoroch',
      'aaya',
      'peyechi',
    ]);

    if (hasAmount && hasAddVerb) {
      if (lower.contains('subscription') || lower.contains('subscribe') || lower.contains('autopay') || draft.recurringInterval != RecurringInterval.none) {
        final subDraft = ParsedTransactionDraft(
          amount: draft.amount,
          type: TransactionType.expense,
          categoryId: draft.categoryId == 'cat_other' ? 'cat_ent' : draft.categoryId,
          paymentMode: draft.paymentMode,
          merchant: draft.merchant,
          note: draft.note,
          recurringInterval: draft.recurringInterval == RecurringInterval.none
              ? RecurringInterval.monthly
              : draft.recurringInterval,
        );
        return ParsedVoiceCommand(
          intent: VoiceCommandIntent.addSubscription,
          draft: subDraft,
        );
      }

      return ParsedVoiceCommand(
        intent: draft.type == TransactionType.income
            ? VoiceCommandIntent.addIncome
            : VoiceCommandIntent.addExpense,
        draft: draft,
      );
    }

    return const ParsedVoiceCommand(intent: VoiceCommandIntent.chat);
  }

  /// Extracts amount, merchant, payment mode, and category from OCR'd bill/receipt text.
  static ParsedTransactionDraft parseReceiptText(String ocrText) {
    final lines = ocrText
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();

    final lower = ocrText.toLowerCase();
    double? totalAmount;

    // Prefer lines explicitly mentioning Total / Net / Grand Total / Paid
    final totalLineRegex = RegExp(
      r'(?:grand\s*total|net\s*amount|total\s*payable|amount\s*paid|total)\s*[:\-]?\s*(?:rs\.?|inr|₹)?\s*([0-9,]+\.?[0-9]{0,2})',
      caseSensitive: false,
    );
    for (final line in lines.reversed) {
      final m = totalLineRegex.firstMatch(line);
      if (m != null) {
        final val = double.tryParse(m.group(1)!.replaceAll(',', ''));
        if (val != null && val > 0 && val < 10000000) {
          totalAmount = val;
          break;
        }
      }
    }

    // Fallback: largest plausible decimal/currency figure in the receipt
    if (totalAmount == null) {
      final numRegex = RegExp(r'(?:rs\.?|inr|₹)?\s*([0-9]{1,3}(?:,[0-9]{2,3})+|[0-9]+\.[0-9]{2})');
      double best = 0;
      for (final m in numRegex.allMatches(ocrText)) {
        final val = double.tryParse(m.group(1)!.replaceAll(',', ''));
        if (val != null && val > best && val < 500000) {
          best = val;
        }
      }
      if (best > 0) totalAmount = best;
    }

    // Merchant is usually one of the first non-numeric header lines
    String merchant = '';
    for (final line in lines.take(5)) {
      final cleaned = line.replaceAll(RegExp(r'[^A-Za-z0-9 &.-]'), '').trim();
      if (cleaned.length >= 3 &&
          !RegExp(r'^\d+$').hasMatch(cleaned) &&
          !cleaned.toLowerCase().contains('tax invoice') &&
          !cleaned.toLowerCase().contains('receipt') &&
          !cleaned.toLowerCase().contains('gstin')) {
        merchant = cleaned;
        break;
      }
    }

    final base = parse(ocrText);
    final catId = guessCategoryId(lower, false);

    return ParsedTransactionDraft(
      amount: totalAmount ?? base.amount,
      type: TransactionType.expense,
      categoryId: catId,
      paymentMode: base.paymentMode,
      merchant: merchant.isEmpty ? _fallbackMerchant(catId) : merchant,
      note: 'Scanned bill (${merchant.isEmpty ? 'Receipt' : merchant})',
    );
  }

  static bool _hasAny(String haystack, List<String> needles) =>
      needles.any(haystack.contains);

  static String _fallbackMerchant(String categoryId) {
    switch (categoryId) {
      case 'cat_food':
        return 'Food Order';
      case 'cat_groceries':
        return 'Grocery Store';
      case 'cat_transport':
        return 'Transit';
      case 'cat_rent':
        return 'Utility / Rent';
      case 'cat_shopping':
        return 'Retail Store';
      case 'cat_health':
        return 'Medical';
      case 'cat_ent':
        return 'Entertainment';
      case 'cat_emi':
        return 'EMI / SIP';
      default:
        return 'Quick Entry';
    }
  }
}
