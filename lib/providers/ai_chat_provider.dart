import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../core/utils/formatters.dart';
import '../data/db/app_database.dart';
import '../data/services/accountant_engine.dart';
import '../data/services/ai_provider.dart';
import '../data/services/security_service.dart';
import '../data/services/smart_parser_service.dart';
import '../data/services/supabase_service.dart';
import '../domain/models/finance_models.dart';
import 'auth_provider.dart';
import 'finance_provider.dart';
import 'settings_provider.dart';

class AiChatState {
  final List<AiChatMessage> messages;
  final bool isSending;
  final TransactionItem? lastSavedTransaction;
  final DateTime? lastSavedAt;

  const AiChatState({
    this.messages = const [],
    this.isSending = false,
    this.lastSavedTransaction,
    this.lastSavedAt,
  });

  AiChatState copyWith({
    List<AiChatMessage>? messages,
    bool? isSending,
    TransactionItem? lastSavedTransaction,
    DateTime? lastSavedAt,
  }) =>
      AiChatState(
        messages: messages ?? this.messages,
        isSending: isSending ?? this.isSending,
        lastSavedTransaction: lastSavedTransaction ?? this.lastSavedTransaction,
        lastSavedAt: lastSavedAt ?? this.lastSavedAt,
      );
}

class AiChatNotifier extends StateNotifier<AiChatState> {
  final Ref _ref;
  final _db = AppDatabase.instance;
  final _uuid = const Uuid();

  AiChatNotifier(this._ref) : super(const AiChatState()) {
    loadMessages();
  }

  Future<void> loadMessages() async {
    final msgs = await _db.getAiMessages();
    if (msgs.isEmpty) {
      final welcome = AiChatMessage(
        id: 'welcome',
        isUser: false,
        content:
            'Namaste! I am **MunimAI**, your personal AI accountant. Speak or type to manage your ledger privately on-device.\n\nTry saying or typing:\n• *"Add 450 lunch at Swiggy via UPI"*\n• *"Add 75000 salary income to bank"*\n• *"Add Netflix subscription 649 monthly on credit card"*\n• *"Fetch my last 5 UPI transactions"*',
        timestamp: DateTime.now(),
        providerLabel: 'MunimAI',
      );
      await _db.insertAiMessage(welcome);
      state = state.copyWith(messages: [welcome]);
    } else {
      state = state.copyWith(messages: msgs);
    }
  }

  Future<void> send(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || state.isSending) return;

    final auth = _ref.read(authProvider);
    if (auth.isBlocked) {
      final blockedMsg = AiChatMessage(
        id: _uuid.v4(),
        isUser: false,
        content:
            'Your account is currently blocked by the administrator${auth.user?.blockReason != null ? ': ${auth.user!.blockReason}' : '.'} Please contact Support in Settings.',
        timestamp: DateTime.now(),
        providerLabel: 'System',
      );
      state = state.copyWith(messages: [...state.messages, blockedMsg]);
      return;
    }

    final settings = _ref.read(settingsProvider);
    if (!settings.isPro && settings.remainingFreeMessages <= 0) {
      final limitMsg = AiChatMessage(
        id: _uuid.v4(),
        isUser: false,
        content:
            'You reached today\'s **${settings.freeDailyLimit} free AI messages** cap. Upgrade to **Pro** in Settings for unlimited AI chats, voice commands, scanned bill OCR, SMS auto-fetch, and Google Drive backup.',
        timestamp: DateTime.now(),
        providerLabel: 'System',
      );
      state = state.copyWith(messages: [...state.messages, limitMsg]);
      return;
    }

    final userMsg = AiChatMessage(
      id: _uuid.v4(),
      isUser: true,
      content: trimmed,
      timestamp: DateTime.now(),
      providerLabel: 'You',
    );
    await _db.insertAiMessage(userMsg);
    state = state.copyWith(
      messages: [...state.messages, userMsg],
      isSending: true,
    );

    try {
      String reply;
      String providerLabel = 'MunimAI Action';
      TransactionItem? savedTx;

      final cmd = SmartParserService.parseVoiceOrCommand(trimmed);
      if (cmd.intent == VoiceCommandIntent.addExpense ||
          cmd.intent == VoiceCommandIntent.addIncome ||
          cmd.intent == VoiceCommandIntent.addSubscription) {
        final result = await _handleVoiceAdd(cmd, trimmed);
        reply = result.$1;
        savedTx = result.$2;
      } else if (cmd.intent == VoiceCommandIntent.fetchTransactions) {
        reply = _handleFetchTransactions(cmd);
      } else {
        final financeState = _ref.read(financeProvider);
        final exactCalc = AccountantEngine.computeExactLedgerAnswer(
          question: trimmed,
          accounts: financeState.accounts,
          transactions: financeState.transactions,
          categoryMap: financeState.categoryMap,
          budgets: financeState.currentMonthBudgets,
          rules: financeState.recurringRules,
          selectedMonth: financeState.selectedMonth,
        );

        final wantsCloud = settings.aiProvider != AiProviderType.free ||
            settings.tier == SubscriptionTier.proHosted ||
            settings.tier == SubscriptionTier.proProfessional;

        if (exactCalc != null && !wantsCloud) {
          reply = exactCalc;
          providerLabel = 'MunimAI Accountant Engine';
        } else if (wantsCloud && !settings.aiCloudConsentGiven) {
          reply =
              '${exactCalc != null ? '$exactCalc\n\n---\n' : ''}🔒 **Privacy Notice:** Sending summarized figures off-device to Cloud AI requires your consent. Enable **Cloud AI Consent** in **Settings** (or use Free On-Device AI with zero data leaving your phone).';
          providerLabel = 'Privacy Guard';
        } else if ((settings.tier == SubscriptionTier.proHosted ||
                settings.tier == SubscriptionTier.proProfessional) &&
            settings.aiProvider == AiProviderType.free) {
          final summary = financeState.buildSummary();
          final ctx = exactCalc != null
              ? '${summary.toPromptContext()}\n\nExact Calculated Result:\n$exactCalc'
              : summary.toPromptContext();
          reply = await SupabaseService.instance.callHostedAiProxy(
            prompt: trimmed,
            summaryContext: ctx,
          );
          providerLabel = 'MunimAI Pro Hosted';
        } else {
          final apiKey =
              await SecurityService.instance.getApiKey(settings.aiProvider);
          if (settings.aiProvider != AiProviderType.free &&
              (apiKey == null || apiKey.trim().isEmpty)) {
            reply =
                '${exactCalc != null ? '$exactCalc\n\n---\n' : ''}🔑 No API key saved for **${settings.aiProvider.name.toUpperCase()}**. Add your key in **Settings → MunimAI Assistant** or switch back to **Free On-Device AI**.';
            providerLabel = 'MunimAI Setup';
          } else {
            final provider = AiProviderFactory.create(
              type: settings.aiProvider,
              apiKey: apiKey,
              model: settings.aiModel,
            );
            final summary = financeState.buildSummary();
            final memory = await _db.getAiMemory();
            final promptWithExact = exactCalc != null
                ? '$trimmed\n\n[Use these verified calculations without changing numbers:\n$exactCalc]'
                : trimmed;

            reply = await provider.sendMessage(
              prompt: promptWithExact,
              summary: summary,
              history: state.messages,
              memory: memory,
            );
            providerLabel = provider.displayName;
          }
        }
      }

      if (!settings.isPro) {
        await _ref.read(settingsProvider.notifier).incrementDailyAiCount();
      }

      final updatedSettings = _ref.read(settingsProvider);
      if (auth.user != null) {
        await SupabaseService.instance.reportAiUsage(
          userId: auth.user!.id,
          aiChatsToday: updatedSettings.dailyAiCount,
          aiEngine: updatedSettings.aiProvider.name,
        );
      }

      if (settings.isPro &&
          (trimmed.toLowerCase().contains('goal') ||
              trimmed.toLowerCase().contains('save'))) {
        await _db.saveAiMemory('last_goal_focus', trimmed);
      }

      final aiMsg = AiChatMessage(
        id: _uuid.v4(),
        isUser: false,
        content: reply,
        timestamp: DateTime.now(),
        providerLabel: providerLabel,
      );
      await _db.insertAiMessage(aiMsg);
      state = state.copyWith(
        messages: [...state.messages, aiMsg],
        isSending: false,
        lastSavedTransaction: savedTx,
        lastSavedAt: savedTx != null ? DateTime.now() : null,
      );
    } catch (e) {
      final errMsg = AiChatMessage(
        id: _uuid.v4(),
        isUser: false,
        content:
            'Could not reach your selected AI provider (${e.toString()}). Switching to offline mode or check your API key in Settings.',
        timestamp: DateTime.now(),
        providerLabel: 'Error',
      );
      state = state.copyWith(
        messages: [...state.messages, errMsg],
        isSending: false,
      );
    }
  }

  Future<(String, TransactionItem?)> _handleVoiceAdd(
    ParsedVoiceCommand cmd,
    String rawText,
  ) async {
    final financeState = _ref.read(financeProvider);
    final reparsed = SmartParserService.parse(
      rawText,
      learnedRules: financeState.learnedCategoryRules,
    );
    final draft = cmd.draft;
    final amount = draft?.amount;
    if (draft == null || amount == null || amount <= 0) {
      return (
        'I heard you want to add a transaction, but I couldn\'t catch the **amount**. Try saying or typing e.g. *"Add 350 lunch at Swiggy via UPI"*.',
        null,
      );
    }
    final effectiveCategory = reparsed.categoryId != 'cat_other'
        ? reparsed.categoryId
        : draft.categoryId;
    final financeNotifier = _ref.read(financeProvider.notifier);
    final accountId = financeNotifier.findAccountIdForMode(draft.paymentMode);
    final now = DateTime.now();

    final tx = TransactionItem(
      id: 'tx_${_uuid.v4()}',
      amount: amount,
      type: draft.type,
      categoryId: effectiveCategory,
      accountId: accountId,
      note: draft.note,
      merchant: draft.merchant,
      date: now,
      paymentMode: draft.paymentMode,
      recurringInterval: draft.recurringInterval,
      createdAt: now,
    );

    await financeNotifier.addOrUpdateTransaction(tx);

    final catName =
        financeState.categoryMap[tx.categoryId]?.name ?? 'General';
    final accName = financeState.accountMap[accountId]?.name ?? 'Account';
    final kindLabel = cmd.intent == VoiceCommandIntent.addSubscription
        ? 'Subscription (${draft.recurringInterval.name})'
        : (draft.type == TransactionType.income ? 'Income' : 'Expense');

    return (
      '''✅ **Saved $kindLabel via Voice/AI!**

• **Amount:** ${Formatters.currency(tx.amount)}
• **Merchant / Title:** ${tx.merchant.isNotEmpty ? tx.merchant : catName}
• **Category:** $catName
• **Account & Mode:** $accName (${tx.paymentMode.name.toUpperCase()})
• **Date:** ${Formatters.shortDate(tx.date)}''',
      tx,
    );
  }

  String _handleFetchTransactions(ParsedVoiceCommand cmd) {
    final finance = _ref.read(financeProvider);
    var items = finance.transactions;

    if (cmd.filterType != null) {
      items = items.where((t) => t.type == cmd.filterType).toList();
    }
    if (cmd.filterMode != null) {
      items = items.where((t) => t.paymentMode == cmd.filterMode).toList();
    }
    if (cmd.onlySubscriptions) {
      items = items.where((t) => t.isRecurring).toList();
    }
    if (cmd.queryKeyword != null && cmd.queryKeyword!.isNotEmpty) {
      final kw = cmd.queryKeyword!.toLowerCase();
      items = items.where((t) {
        final catName = (finance.categoryMap[t.categoryId]?.name ?? '').toLowerCase();
        return t.merchant.toLowerCase().contains(kw) ||
            t.note.toLowerCase().contains(kw) ||
            catName.contains(kw);
      }).toList();
    }

    final limited = items.take(cmd.limit).toList();
    if (limited.isEmpty) {
      return 'No matching transactions found in your local ledger.';
    }

    final total = limited.fold<double>(
      0,
      (sum, t) => sum + (t.type == TransactionType.income ? t.amount : -t.amount),
    );
    final lines = limited.map((t) {
      final sign = t.type == TransactionType.income ? '+' : '-';
      final cat = finance.categoryMap[t.categoryId]?.name ?? 'Other';
      return '• **${Formatters.shortDate(t.date)}** · ${t.merchant.isNotEmpty ? t.merchant : cat} ($sign${Formatters.currency(t.amount)}, ${t.paymentMode.name.toUpperCase()})';
    }).join('\n');

    return '''📋 **Fetched ${limited.length} Transaction(s):**

$lines

**Net of shown items:** ${Formatters.currency(total)}''';
  }

  Future<void> clearChat() async {
    await _db.clearAiMessages();
    state = state.copyWith(messages: []);
    await loadMessages();
  }
}

final aiChatProvider = StateNotifierProvider<AiChatNotifier, AiChatState>(
  (ref) => AiChatNotifier(ref),
);
