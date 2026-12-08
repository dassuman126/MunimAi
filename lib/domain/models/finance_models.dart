import 'package:flutter/material.dart';

enum TransactionType { expense, income }

enum PaymentMode { upi, cash, card, bank, wallet }

enum RecurringInterval { none, daily, weekly, monthly, yearly }

enum AiProviderType { free, gemini, claude, openai, openrouter }

enum SubscriptionTier { free, proByok, proHosted, proProfessional }

class AccountItem {
  final String id;
  final String name;
  final String kind; // Bank, UPI, Cash, Credit Card
  final double initialBalance;
  final int colorValue;
  final String iconName;
  final double creditLimit;
  final String accountDetails;

  const AccountItem({
    required this.id,
    required this.name,
    required this.kind,
    required this.initialBalance,
    required this.colorValue,
    required this.iconName,
    this.creditLimit = 0,
    this.accountDetails = '',
  });

  bool get isCreditCard =>
      kind.toLowerCase() == 'card' || kind.toLowerCase() == 'credit card';

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'kind': kind,
        'initial_balance': initialBalance,
        'color_value': colorValue,
        'icon_name': iconName,
        'credit_limit': creditLimit,
        'account_details': accountDetails,
      };

  factory AccountItem.fromMap(Map<String, dynamic> m) => AccountItem(
        id: m['id'] as String,
        name: m['name'] as String,
        kind: m['kind'] as String,
        initialBalance: (m['initial_balance'] as num).toDouble(),
        colorValue: m['color_value'] as int,
        iconName: m['icon_name'] as String,
        creditLimit: (m['credit_limit'] as num?)?.toDouble() ?? 0,
        accountDetails: m['account_details'] as String? ?? '',
      );
}

class CategoryItem {
  final String id;
  final String name;
  final TransactionType type;
  final int iconCodePoint;
  final int colorValue;
  final bool isCustom;

  const CategoryItem({
    required this.id,
    required this.name,
    required this.type,
    required this.iconCodePoint,
    required this.colorValue,
    this.isCustom = false,
  });

  IconData get icon => _iconFromCode(iconCodePoint);
  Color get color => Color(colorValue);

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'type': type.name,
        'icon_code': iconCodePoint,
        'color_value': colorValue,
        'is_custom': isCustom ? 1 : 0,
      };

  factory CategoryItem.fromMap(Map<String, dynamic> m) => CategoryItem(
        id: m['id'] as String,
        name: m['name'] as String,
        type: (m['type'] as String) == 'income'
            ? TransactionType.income
            : TransactionType.expense,
        iconCodePoint: m['icon_code'] as int,
        colorValue: m['color_value'] as int,
        isCustom: (m['is_custom'] as int? ?? 0) == 1,
      );
}

class TransactionItem {
  final String id;
  final double amount;
  final TransactionType type;
  final String categoryId;
  final String accountId;
  final String note;
  final String merchant;
  final DateTime date;
  final PaymentMode paymentMode;
  final RecurringInterval recurringInterval;
  final String? receiptPath;
  final DateTime createdAt;
  final bool isTransfer;
  final String? transferAccountId;
  final bool isBusiness;
  final String taxTag; // '', '123_80C', '80D', 'HRA', 'GST_INPUT', 'TDS'
  final String ledgerScope; // 'personal' | 'family' | 'business'
  final String source; // 'user' | 'tour' | 'demo'

  const TransactionItem({
    required this.id,
    required this.amount,
    required this.type,
    required this.categoryId,
    required this.accountId,
    required this.note,
    required this.merchant,
    required this.date,
    required this.paymentMode,
    this.recurringInterval = RecurringInterval.none,
    this.receiptPath,
    required this.createdAt,
    this.isTransfer = false,
    this.transferAccountId,
    this.isBusiness = false,
    this.taxTag = '',
    this.ledgerScope = 'personal',
    this.source = 'user',
  });

  bool get isRecurring => recurringInterval != RecurringInterval.none;

  Map<String, dynamic> toMap() => {
        'id': id,
        'amount': amount,
        'type': type.name,
        'category_id': categoryId,
        'account_id': accountId,
        'note': note,
        'merchant': merchant,
        'date': date.millisecondsSinceEpoch,
        'payment_mode': paymentMode.name,
        'recurring_interval': recurringInterval.name,
        'receipt_path': receiptPath,
        'created_at': createdAt.millisecondsSinceEpoch,
        'is_transfer': isTransfer ? 1 : 0,
        'transfer_account_id': transferAccountId,
        'is_business': isBusiness ? 1 : 0,
        'tax_tag': taxTag,
        'ledger_scope': ledgerScope,
        'source': source,
      };

  factory TransactionItem.fromMap(Map<String, dynamic> m) => TransactionItem(
        id: m['id'] as String,
        amount: (m['amount'] as num).toDouble(),
        type: (m['type'] as String) == 'income'
            ? TransactionType.income
            : TransactionType.expense,
        categoryId: m['category_id'] as String,
        accountId: m['account_id'] as String,
        note: m['note'] as String? ?? '',
        merchant: m['merchant'] as String? ?? '',
        date: DateTime.fromMillisecondsSinceEpoch(m['date'] as int),
        paymentMode: PaymentMode.values.firstWhere(
          (e) => e.name == (m['payment_mode'] as String? ?? 'upi'),
          orElse: () => PaymentMode.upi,
        ),
        recurringInterval: RecurringInterval.values.firstWhere(
          (e) => e.name == (m['recurring_interval'] as String? ?? 'none'),
          orElse: () => RecurringInterval.none,
        ),
        receiptPath: m['receipt_path'] as String?,
        createdAt: DateTime.fromMillisecondsSinceEpoch(m['created_at'] as int),
        isTransfer: (m['is_transfer'] as int? ?? 0) == 1,
        transferAccountId: m['transfer_account_id'] as String?,
        isBusiness: (m['is_business'] as int? ?? 0) == 1,
        taxTag: m['tax_tag'] as String? ?? '',
        ledgerScope: m['ledger_scope'] as String? ?? 'personal',
        source: m['source'] as String? ?? 'user',
      );
}

class BudgetItem {
  final String id;
  final String categoryId;
  final String monthKey;
  final double limitAmount;

  const BudgetItem({
    required this.id,
    required this.categoryId,
    required this.monthKey,
    required this.limitAmount,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'category_id': categoryId,
        'month_key': monthKey,
        'limit_amount': limitAmount,
      };

  factory BudgetItem.fromMap(Map<String, dynamic> m) => BudgetItem(
        id: m['id'] as String,
        categoryId: m['category_id'] as String,
        monthKey: m['month_key'] as String,
        limitAmount: (m['limit_amount'] as num).toDouble(),
      );
}

class GoalItem {
  final String id;
  final String title;
  final double targetAmount;
  final double savedAmount;
  final DateTime targetDate;
  final double monthlyContribution;
  final int colorValue;
  final int iconCodePoint;

  const GoalItem({
    required this.id,
    required this.title,
    required this.targetAmount,
    required this.savedAmount,
    required this.targetDate,
    required this.monthlyContribution,
    required this.colorValue,
    required this.iconCodePoint,
  });

  double get progress =>
      targetAmount <= 0 ? 0 : (savedAmount / targetAmount).clamp(0.0, 1.0);
  double get remaining => (targetAmount - savedAmount).clamp(0.0, double.infinity);

  IconData get icon => _iconFromCode(iconCodePoint);
  Color get color => Color(colorValue);

  Map<String, dynamic> toMap() => {
        'id': id,
        'title': title,
        'target_amount': targetAmount,
        'saved_amount': savedAmount,
        'target_date': targetDate.millisecondsSinceEpoch,
        'monthly_contribution': monthlyContribution,
        'color_value': colorValue,
        'icon_code': iconCodePoint,
      };

  factory GoalItem.fromMap(Map<String, dynamic> m) => GoalItem(
        id: m['id'] as String,
        title: m['title'] as String,
        targetAmount: (m['target_amount'] as num).toDouble(),
        savedAmount: (m['saved_amount'] as num).toDouble(),
        targetDate: DateTime.fromMillisecondsSinceEpoch(m['target_date'] as int),
        monthlyContribution: (m['monthly_contribution'] as num).toDouble(),
        colorValue: m['color_value'] as int,
        iconCodePoint: m['icon_code'] as int,
      );
}

class RecurringRule {
  final String id;
  final String title;
  final double amount;
  final TransactionType type;
  final String categoryId;
  final String accountId;
  final PaymentMode paymentMode;
  final RecurringInterval interval;
  final DateTime nextDueDate;
  final bool isActive;

  const RecurringRule({
    required this.id,
    required this.title,
    required this.amount,
    required this.type,
    required this.categoryId,
    required this.accountId,
    required this.paymentMode,
    required this.interval,
    required this.nextDueDate,
    this.isActive = true,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'title': title,
        'amount': amount,
        'type': type.name,
        'category_id': categoryId,
        'account_id': accountId,
        'payment_mode': paymentMode.name,
        'interval': interval.name,
        'next_due_date': nextDueDate.millisecondsSinceEpoch,
        'is_active': isActive ? 1 : 0,
      };

  factory RecurringRule.fromMap(Map<String, dynamic> m) => RecurringRule(
        id: m['id'] as String,
        title: m['title'] as String,
        amount: (m['amount'] as num).toDouble(),
        type: (m['type'] as String) == 'income'
            ? TransactionType.income
            : TransactionType.expense,
        categoryId: m['category_id'] as String,
        accountId: m['account_id'] as String,
        paymentMode: PaymentMode.values.firstWhere(
          (e) => e.name == (m['payment_mode'] as String? ?? 'upi'),
          orElse: () => PaymentMode.upi,
        ),
        interval: RecurringInterval.values.firstWhere(
          (e) => e.name == (m['interval'] as String? ?? 'monthly'),
          orElse: () => RecurringInterval.monthly,
        ),
        nextDueDate: DateTime.fromMillisecondsSinceEpoch(m['next_due_date'] as int),
        isActive: (m['is_active'] as int? ?? 1) == 1,
      );
}

class AiChatMessage {
  final String id;
  final bool isUser;
  final String content;
  final DateTime timestamp;
  final String providerLabel;

  const AiChatMessage({
    required this.id,
    required this.isUser,
    required this.content,
    required this.timestamp,
    required this.providerLabel,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'is_user': isUser ? 1 : 0,
        'content': content,
        'timestamp': timestamp.millisecondsSinceEpoch,
        'provider_label': providerLabel,
      };

  factory AiChatMessage.fromMap(Map<String, dynamic> m) => AiChatMessage(
        id: m['id'] as String,
        isUser: (m['is_user'] as int) == 1,
        content: m['content'] as String,
        timestamp: DateTime.fromMillisecondsSinceEpoch(m['timestamp'] as int),
        providerLabel: m['provider_label'] as String? ?? 'MunimAI',
      );
}

class FinancialContextSummary {
  final String monthLabel;
  final double totalIncome;
  final double totalExpense;
  final double prevMonthExpense;
  final double netWorth;
  final Map<String, double> categoryTotals;
  final List<String> overBudgetAlerts;
  final List<String> upcomingBills;
  final List<String> goalsSummary;
  final List<String> anomalyAlerts;

  const FinancialContextSummary({
    required this.monthLabel,
    required this.totalIncome,
    required this.totalExpense,
    required this.prevMonthExpense,
    required this.netWorth,
    required this.categoryTotals,
    required this.overBudgetAlerts,
    required this.upcomingBills,
    required this.goalsSummary,
    required this.anomalyAlerts,
  });

  String toPromptContext() {
    final buf = StringBuffer()
      ..writeln('Period: $monthLabel')
      ..writeln('Net Worth: ₹${netWorth.toStringAsFixed(0)}')
      ..writeln('Income: ₹${totalIncome.toStringAsFixed(0)}')
      ..writeln('Expense: ₹${totalExpense.toStringAsFixed(0)}')
      ..writeln('Last Month Expense: ₹${prevMonthExpense.toStringAsFixed(0)}')
      ..writeln('Category Spend:');
    categoryTotals.forEach((k, v) {
      buf.writeln('- $k: ₹${v.toStringAsFixed(0)}');
    });
    if (overBudgetAlerts.isNotEmpty) {
      buf.writeln('Budget Alerts: ${overBudgetAlerts.join('; ')}');
    }
    if (upcomingBills.isNotEmpty) {
      buf.writeln('Upcoming Bills/SIP: ${upcomingBills.join('; ')}');
    }
    if (goalsSummary.isNotEmpty) {
      buf.writeln('Goals: ${goalsSummary.join('; ')}');
    }
    if (anomalyAlerts.isNotEmpty) {
      buf.writeln('Anomalies/Subscriptions: ${anomalyAlerts.join('; ')}');
    }
    return buf.toString();
  }
}

/// Constant icon lookup table so tree-shaking icons works in release builds!
IconData _iconFromCode(int code) {
  const map = <int, IconData>{
    0xe532: Icons.restaurant,
    0xe59c: Icons.shopping_cart,
    0xe1d7: Icons.directions_car,
    0xe318: Icons.home,
    0xe59a: Icons.shopping_bag,
    0xe3f3: Icons.local_hospital,
    0xe40d: Icons.movie,
    0xe040: Icons.account_balance,
    0xe559: Icons.school,
    0xe6e1: Icons.work,
    0xe37c: Icons.laptop_mac,
    0xe67f: Icons.trending_up,
    0xe227: Icons.flight,
    0xe1b1: Icons.devices,
    0xe564: Icons.shield,
    0xe148: Icons.category,
    0xe263: Icons.fitness_center,
    0xe4a1: Icons.pets,
    0xe80d: Icons.card_giftcard,
    0xe25b: Icons.bolt,
  };
  return map[code] ?? Icons.category;
}

class AppIcons {
  static const int food = 0xe532;
  static const int groceries = 0xe59c;
  static const int transport = 0xe1d7;
  static const int home = 0xe318;
  static const int shopping = 0xe59a;
  static const int health = 0xe3f3;
  static const int entertainment = 0xe40d;
  static const int emi = 0xe040;
  static const int education = 0xe559;
  static const int salary = 0xe6e1;
  static const int freelance = 0xe37c;
  static const int investment = 0xe67f;
  static const int flight = 0xe227;
  static const int gadget = 0xe1b1;
  static const int emergency = 0xe564;
  static const int other = 0xe148;
  static const int fitness = 0xe263;
  static const int gifts = 0xe80d;
  static const int utilities = 0xe25b;

  static const selectableCategoryIcons = <int>[
    food,
    groceries,
    transport,
    home,
    shopping,
    health,
    entertainment,
    emi,
    education,
    utilities,
    fitness,
    gifts,
    salary,
    freelance,
    investment,
    flight,
    gadget,
    emergency,
    other,
  ];
}

/// User metadata synced with Supabase (strictly NO transaction/financial data stored remotely)
class UserProfile {
  final String id;
  final String username;
  final String email;
  final String fullName;
  final String authProvider; // 'password' | 'gmail' | 'local'
  final SubscriptionTier plan;
  final bool isBlocked;
  final String? blockReason;
  final int aiChatsToday;
  final String aiEngine;
  final DateTime createdAt;

  const UserProfile({
    required this.id,
    required this.username,
    required this.email,
    required this.fullName,
    required this.authProvider,
    this.plan = SubscriptionTier.free,
    this.isBlocked = false,
    this.blockReason,
    this.aiChatsToday = 0,
    this.aiEngine = 'free',
    required this.createdAt,
  });

  String get initials {
    final parts = fullName.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) {
      return username.isNotEmpty ? username[0].toUpperCase() : 'M';
    }
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'username': username,
        'email': email,
        'full_name': fullName,
        'auth_provider': authProvider,
        'plan': _planToSnake(plan),
        'is_blocked': isBlocked,
        'block_reason': blockReason,
        'ai_chats_today': aiChatsToday,
        'ai_engine': aiEngine,
        'created_at': createdAt.toIso8601String(),
      };

  factory UserProfile.fromJson(Map<String, dynamic> json) => UserProfile(
        id: json['id'] as String? ?? '',
        username: json['username'] as String? ?? '',
        email: json['email'] as String? ?? '',
        fullName: json['full_name'] as String? ??
            (json['username'] as String? ?? 'Munim User'),
        authProvider: json['auth_provider'] as String? ?? 'password',
        plan: _planFromSnake(json['plan'] as String? ?? 'free'),
        isBlocked: json['is_blocked'] as bool? ?? false,
        blockReason: json['block_reason'] as String?,
        aiChatsToday: (json['ai_chats_today'] as num?)?.toInt() ?? 0,
        aiEngine: json['ai_engine'] as String? ?? 'free',
        createdAt: DateTime.tryParse(json['created_at'] as String? ?? '') ??
            DateTime.now(),
      );

  static String _planToSnake(SubscriptionTier tier) {
    switch (tier) {
      case SubscriptionTier.free:
        return 'free';
      case SubscriptionTier.proByok:
        return 'pro_byok';
      case SubscriptionTier.proHosted:
        return 'pro_hosted';
      case SubscriptionTier.proProfessional:
        return 'pro_professional';
    }
  }

  static SubscriptionTier _planFromSnake(String s) {
    switch (s) {
      case 'pro_byok':
      case 'proByok':
        return SubscriptionTier.proByok;
      case 'pro_hosted':
      case 'proHosted':
        return SubscriptionTier.proHosted;
      case 'pro_professional':
      case 'proProfessional':
        return SubscriptionTier.proProfessional;
      default:
        return SubscriptionTier.free;
    }
  }
}

class AdminNotificationItem {
  final String id;
  final String title;
  final String body;
  final String targetAudience; // 'all' | 'free' | 'pro' | 'user'
  final String? targetUserId;
  final DateTime createdAt;
  final bool isRead;

  const AdminNotificationItem({
    required this.id,
    required this.title,
    required this.body,
    this.targetAudience = 'all',
    this.targetUserId,
    required this.createdAt,
    this.isRead = false,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'title': title,
        'body': body,
        'target_audience': targetAudience,
        'target_user_id': targetUserId,
        'created_at': createdAt.millisecondsSinceEpoch,
        'is_read': isRead ? 1 : 0,
      };

  factory AdminNotificationItem.fromMap(Map<String, dynamic> m) =>
      AdminNotificationItem(
        id: m['id'] as String,
        title: m['title'] as String? ?? 'MunimAI Update',
        body: m['body'] as String? ?? '',
        targetAudience: m['target_audience'] as String? ?? 'all',
        targetUserId: m['target_user_id'] as String?,
        createdAt: m['created_at'] is int
            ? DateTime.fromMillisecondsSinceEpoch(m['created_at'] as int)
            : (DateTime.tryParse(m['created_at']?.toString() ?? '') ??
                DateTime.now()),
        isRead: (m['is_read'] as int? ?? 0) == 1,
      );
}

